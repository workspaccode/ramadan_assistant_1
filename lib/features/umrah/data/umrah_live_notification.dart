import 'dart:async';

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/di/service_locator.dart';
import '../../../core/platform/home_widgets.dart';
import '../../../core/persistence/document_store.dart';
import '../../../core/persistence/drift_document_store.dart';
import '../../../core/platform/feature_platform.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/local/database/app_database.dart';
import '../domain/umrah_live.dart';
import '../domain/umrah_models.dart';
import '../presentation/umrah_strings.dart';
import 'umrah_repository.dart';

/// Android adapter: one silent, updatable progress notification.
///
/// It is public on the lock screen and deliberately not "ongoing", because
/// Android only bridges non-ongoing notifications to Wear OS watches — that
/// is what lets the pilgrim press «أتممت الشوط» from the wrist.
class UmrahLiveNotification implements UmrahLiveSurface {
  UmrahLiveNotification({AwesomeNotifications? plugin})
    : _plugin = plugin ?? AwesomeNotifications();

  final AwesomeNotifications _plugin;

  static const notificationId = 7707;
  static const channelKey = 'umrah_live';
  static const payloadType = 'umrah';
  static const roundKey = 'UMRAH_ROUND';
  static const undoKey = 'UMRAH_UNDO';
  static const _prefEnabled = 'umrah_live_enabled';
  static const _prefLanguage = 'language_code';

  static final _changes = StreamController<void>.broadcast();

  static NotificationChannel channel() => NotificationChannel(
    channelKey: channelKey,
    channelName: 'Umrah progress',
    channelDescription: 'Current round on the lock screen and a paired watch',
    defaultColor: AppTheme.primaryColor,
    importance: NotificationImportance.Default,
    playSound: false,
    enableVibration: false,
    channelShowBadge: false,
    defaultPrivacy: NotificationPrivacy.Public,
  );

  @override
  Stream<void> get externalChanges => _changes.stream;

  @override
  Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_prefEnabled) ?? true;

  @override
  Future<void> setEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance()).setBool(_prefEnabled, enabled);

  @override
  Future<void> clear() async {
    try {
      await _plugin.cancel(notificationId);
    } catch (e) {
      debugPrint('Umrah live clear failed: $e');
    }
  }

  @override
  Future<void> show(UmrahProgress progress) async {
    final prefs = await SharedPreferences.getInstance();
    final language = prefs.getString(_prefLanguage) ?? 'ar';
    final content = liveContent(progress, language);
    // The home-screen widget mirrors the step whether or not the
    // lock-screen notification is switched on.
    await HomeWidgets.publishUmrah(
      active: progress.isLive,
      title: content.title,
      body: content.body,
      percent: content.percent,
      idle: umrahTextFor(language, 'widget_idle'),
    );
    if (!progress.isLive || !await isEnabled()) return clear();
    try {
      await _plugin.createNotification(
        content:
            NotificationContent(
                id: notificationId,
                channelKey: channelKey,
                title: content.title,
                body: content.body,
                category: NotificationCategory.Progress,
                notificationLayout: NotificationLayout.ProgressBar,
                progress: content.percent,
                payload: const {'type': payloadType},
                autoDismissible: false,
                showWhen: false,
              )
              // Shown in full on the lock screen even when the phone hides
              // private notification content (nothing sensitive here).
              // awesome_notifications 0.12 has no constructor parameter for it.
              // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
              ..privacy = NotificationPrivacy.Public,
        actionButtons: [
          NotificationActionButton(
            key: roundKey,
            label: content.action,
            actionType: ActionType.SilentAction,
            autoDismissible: false,
            showInCompactView: true,
          ),
          if (content.canUndo)
            NotificationActionButton(
              key: undoKey,
              label: content.undo,
              actionType: ActionType.SilentAction,
              autoDismissible: false,
            ),
        ],
      );
    } catch (e) {
      // Notifications may be blocked; the in-app counter is unaffected.
      debugPrint('Umrah live show failed: $e');
    }
  }

  /// Pure text/state for the surface; kept separate so it can be tested.
  @visibleForTesting
  static UmrahLiveContent liveContent(UmrahProgress p, String language) {
    String t(String key, [Map<String, Object> args = const {}]) =>
        umrahTextFor(language, key, args: args);
    String n(int value) => language == 'ar' ? _arabicDigits(value) : '$value';
    final undo = t('live_btn_undo');
    return switch (p.stage) {
      UmrahStage.tawaf => UmrahLiveContent(
        title: t('live_tawaf', {'n': n(p.tawafRounds + 1)}),
        body: UmrahDuas.rukn,
        action: t('live_btn_round'),
        undo: undo,
        percent: p.tawafRounds / UmrahProgress.rounds * 100,
        canUndo: p.tawafRounds > 0,
      ),
      UmrahStage.sai => UmrahLiveContent(
        title: t('live_sai', {'n': n(p.saiLaps + 1)}),
        body: UmrahDuas.saiDua,
        action: t('live_btn_round'),
        undo: undo,
        percent: p.saiLaps / UmrahProgress.rounds * 100,
        canUndo: true,
      ),
      UmrahStage.afterTawaf => UmrahLiveContent(
        title: t('live_after'),
        body: t('live_after_body'),
        action: t('go_sai'),
        undo: undo,
        percent: 100,
        canUndo: true,
      ),
      UmrahStage.closing => UmrahLiveContent(
        title: t('live_closing'),
        body: t('live_closing_body'),
        action: t('finish'),
        undo: undo,
        percent: 100,
        canUndo: true,
      ),
      _ => UmrahLiveContent(
        title: t('title'),
        body: '',
        action: '',
        undo: undo,
        percent: 0,
        canUndo: false,
      ),
    };
  }

  /// Handles the buttons of this notification. Runs on the main isolate when
  /// the app is alive and in a fresh background engine when it is not.
  /// Returns false for notifications that belong to other features.
  static Future<bool> handleAction(ReceivedAction action) async {
    if (action.payload?['type'] != payloadType) return false;
    final key = action.buttonKeyPressed;
    if (key != roundKey && key != undoKey) {
      FeatureNavigation.request(AppShortcut.umrah);
      return true;
    }
    await applyStep(forward: key == roundKey);
    return true;
  }

  /// One step taken outside the app — a lock-screen button or the watch.
  /// Saves it, refreshes the lock screen, the widget and the paired watch,
  /// and tells an open Umrah screen to reload.
  static Future<UmrahProgress> applyStep({required bool forward}) async {
    final repository = UmrahRepository(_store());
    final current = await repository.load();
    final next = forward ? current.advance() : current.undoRound();
    if (next != current) await repository.save(next);
    await UmrahLiveNotification().show(next);
    _changes.add(null);
    return next;
  }

  /// The app's shared store when it is running; otherwise a short-lived one.
  static DocumentStore _store() => sl.isRegistered<DocumentStore>()
      ? sl<DocumentStore>()
      : DriftDocumentStore(AppDatabase());

  static String _arabicDigits(int value) => '$value'.replaceAllMapped(
    RegExp('[0-9]'),
    (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
  );
}

@immutable
class UmrahLiveContent {
  const UmrahLiveContent({
    required this.title,
    required this.body,
    required this.action,
    required this.undo,
    required this.percent,
    required this.canUndo,
  });
  final String title;
  final String body;
  final String action;
  final String undo;
  final double percent;
  final bool canUndo;
}
