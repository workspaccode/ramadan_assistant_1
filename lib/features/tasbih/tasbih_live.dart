import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Locale;

import 'package:awesome_notifications/awesome_notifications.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/extensions/context_extensions.dart';
import '../../core/l10n/app_localizations.dart';
import '../../core/platform/home_widgets.dart';
import '../../core/platform/feature_platform.dart';
import '../../core/theme/app_theme.dart';

/// The counter as it stands right now: enough to restore it after the app
/// was closed and to count from the lock screen without the app running.
@immutable
class TasbihSnapshot {
  const TasbihSnapshot({
    required this.dhikr,
    required this.target,
    required this.count,
    this.rowId,
    this.saved = 0,
  });

  final String dhikr;
  final int target;
  final int count;

  /// The history row this set is already saved in, if any, and the count
  /// last written to it. Kept across restarts so a relaunch updates that
  /// row instead of saving the same set again. The native widget and watch
  /// paths only change `count` and keep these keys.
  final int? rowId;
  final int saved;

  TasbihSnapshot withCount(int value) => TasbihSnapshot(
    dhikr: dhikr,
    target: target,
    count: value,
    rowId: rowId,
    saved: saved,
  );

  Map<String, Object> toJson() => {
    'dhikr': dhikr,
    'target': target,
    'count': count,
    'rowId': ?rowId,
    if (rowId != null) 'saved': saved,
  };

  /// Null for damaged or foreign payloads; counts never go negative.
  static TasbihSnapshot? fromJson(Object? json) {
    if (json is! Map) return null;
    final dhikr = json['dhikr'], target = json['target'], count = json['count'];
    if (dhikr is! String || dhikr.isEmpty) return null;
    if (target is! int || target <= 0 || count is! int) return null;
    final rowId = json['rowId'], saved = json['saved'];
    return TasbihSnapshot(
      dhikr: dhikr,
      target: target,
      count: count < 0 ? 0 : count,
      rowId: rowId is int ? rowId : null,
      saved: rowId is int && saved is int && saved > 0 ? saved : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is TasbihSnapshot &&
      other.dhikr == dhikr &&
      other.target == target &&
      other.count == count &&
      other.rowId == rowId &&
      other.saved == saved;

  @override
  int get hashCode => Object.hash(dhikr, target, count, rowId, saved);
}

/// Keeps the in-progress count across app restarts.
abstract interface class TasbihCounterStore {
  Future<TasbihSnapshot?> load();
  Future<void> save(TasbihSnapshot snapshot);
}

class PrefsTasbihCounterStore implements TasbihCounterStore {
  static const key = 'tasbih_current';

  @override
  Future<TasbihSnapshot?> load() async {
    final prefs = await SharedPreferences.getInstance();
    // The home-screen widget's «+١» writes this value natively.
    await prefs.reload();
    final raw = prefs.getString(key);
    if (raw == null) return null;
    try {
      return TasbihSnapshot.fromJson(jsonDecode(raw));
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> save(TasbihSnapshot snapshot) async =>
      (await SharedPreferences.getInstance()).setString(
        key,
        jsonEncode(snapshot.toJson()),
      );
}

enum TasbihLiveAction { increment, undo }

/// Mirrors the counter on the lock screen and a paired watch. Off by default:
/// unlike a single Umrah, the tasbih is always "in progress".
abstract interface class TasbihLiveSurface {
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);
  Future<void> show(TasbihSnapshot snapshot);
  Future<void> clear();

  /// +1 / undo pressed outside the app while the app is running.
  Stream<TasbihLiveAction> get actions;
}

/// Android adapter: a silent progress notification with «+١» and «تراجع».
/// Not "ongoing", so Android bridges it to a paired Wear OS watch.
class TasbihLiveNotification implements TasbihLiveSurface {
  TasbihLiveNotification({AwesomeNotifications? plugin})
    : _plugin = plugin ?? AwesomeNotifications();

  final AwesomeNotifications _plugin;

  static const notificationId = 7708;
  static const channelKey = 'tasbih_live';
  static const payloadType = 'tasbih_live';
  static const plusKey = 'TASBIH_PLUS';
  static const undoKey = 'TASBIH_UNDO';
  static const _prefEnabled = 'tasbih_live_enabled';

  /// "dhikr|count" of the last completion announced, so a target is
  /// announced once (counting back and forth over it does not repeat it).
  /// Shared with the native widget and watch paths (Widgets.kt).
  static const milestoneKey = 'tasbih_milestone';
  static const doneChannelKey = 'tasbih_done';
  static const doneNotificationId = 7709;
  static const _prefLanguage = 'language_code';

  static final _actions = StreamController<TasbihLiveAction>.broadcast();

  static NotificationChannel channel() => NotificationChannel(
    channelKey: channelKey,
    channelName: 'Tasbih counter',
    channelDescription: 'The counter on the lock screen and a paired watch',
    defaultColor: AppTheme.primaryColor,
    importance: NotificationImportance.Default,
    playSound: false,
    enableVibration: false,
    channelShowBadge: false,
    defaultPrivacy: NotificationPrivacy.Public,
  );

  /// A separate, alerting channel: the counter itself stays silent, but
  /// reaching the target vibrates the phone and any watch that mirrors
  /// notifications (watches only forward new, alerting notifications).
  static NotificationChannel doneChannel() => NotificationChannel(
    channelKey: doneChannelKey,
    channelName: 'Tasbih completed',
    channelDescription: 'When a tasbih target is reached',
    defaultColor: AppTheme.primaryColor,
    importance: NotificationImportance.High,
    enableVibration: true,
    playSound: true,
    channelShowBadge: false,
    defaultPrivacy: NotificationPrivacy.Public,
  );

  /// Whether [count] just completed a round of [target] that was not
  /// announced yet ([last] is the saved [milestoneKey]).
  @visibleForTesting
  static bool isNewMilestone(TasbihSnapshot s, String? last) =>
      s.count > 0 &&
      s.target > 0 &&
      s.count % s.target == 0 &&
      last != '${s.dhikr}|${s.count}';

  Future<void> _announceMilestone(
    TasbihSnapshot s,
    AppLocalizations l,
    SharedPreferences prefs,
  ) async {
    if (!isNewMilestone(s, prefs.getString(milestoneKey))) return;
    await prefs.setString(milestoneKey, '${s.dhikr}|${s.count}');
    final content = liveContent(s, l);
    try {
      await _plugin.createNotification(
        content: NotificationContent(
          id: doneNotificationId,
          channelKey: doneChannelKey,
          title: content.doneTitle,
          body: content.doneBody,
          category: NotificationCategory.Status,
          payload: const {'type': payloadType},
        ),
      );
    } catch (e) {
      debugPrint('Tasbih completion not shown: $e');
    }
  }

  @override
  Stream<TasbihLiveAction> get actions => _actions.stream;

  @override
  Future<bool> isEnabled() async =>
      (await SharedPreferences.getInstance()).getBool(_prefEnabled) ?? false;

  @override
  Future<void> setEnabled(bool enabled) async =>
      (await SharedPreferences.getInstance()).setBool(_prefEnabled, enabled);

  @override
  Future<void> clear() async {
    try {
      await _plugin.cancel(notificationId);
    } catch (e) {
      debugPrint('Tasbih live clear failed: $e');
    }
  }

  @override
  Future<void> show(TasbihSnapshot snapshot) async {
    if (!await isEnabled()) return;
    final prefs = await SharedPreferences.getInstance();
    final l10n = lookupAppLocalizations(
      Locale(prefs.getString(_prefLanguage) ?? 'ar'),
    );
    final content = liveContent(snapshot, l10n);
    await _announceMilestone(snapshot, l10n, prefs);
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
            key: plusKey,
            label: content.plus,
            actionType: ActionType.SilentAction,
            autoDismissible: false,
            showInCompactView: true,
          ),
          if (snapshot.count > 0)
            NotificationActionButton(
              key: undoKey,
              label: content.undo,
              actionType: ActionType.SilentAction,
              autoDismissible: false,
            ),
        ],
      );
    } catch (e) {
      debugPrint('Tasbih live show failed: $e');
    }
  }

  @visibleForTesting
  static TasbihLiveContent liveContent(TasbihSnapshot s, AppLocalizations l) {
    final arabic = l.localeName == 'ar';
    String n(int value) => arabic
        ? '$value'.replaceAllMapped(
            RegExp('[0-9]'),
            (m) => '٠١٢٣٤٥٦٧٨٩'[int.parse(m[0]!)],
          )
        : '$value';
    if (!AppLocalizationsLookup.isReady) AppLocalizationsLookup.initWith(l);
    final done = s.count >= s.target;
    return TasbihLiveContent(
      title: '${s.dhikr.tr()} · ${n(s.count)} / ${n(s.target)}',
      doneTitle: '✓ ${s.dhikr.tr()} · ${n(s.count)}',
      doneBody: l.tasbih_live_done(n(s.target), n(s.target)),
      body: done
          ? l.tasbih_live_done(n(s.count), n(s.target))
          : '${l.ui_remaining}: ${n(s.target - s.count)}',
      plus: l.tasbih_live_plus,
      undo: l.tasbih_live_undo,
      percent: (s.count / s.target * 100).clamp(0, 100).toDouble(),
    );
  }

  /// Runs on the main isolate when the app is alive (the open counter takes
  /// the action) and in a background engine otherwise (the saved count is
  /// changed directly and restored when the app opens).
  static Future<bool> handleAction(
    ReceivedAction action, {
    TasbihCounterStore? store,
  }) async {
    if (action.payload?['type'] != payloadType) return false;
    final key = action.buttonKeyPressed;
    if (key != plusKey && key != undoKey) {
      FeatureNavigation.request(AppShortcut.tasbih);
      return true;
    }
    final live = key == plusKey
        ? TasbihLiveAction.increment
        : TasbihLiveAction.undo;
    if (_actions.hasListener) {
      _actions.add(live);
      return true;
    }
    final counter = store ?? PrefsTasbihCounterStore();
    final current = await counter.load();
    if (current == null) return true;
    final next = current.withCount(
      live == TasbihLiveAction.increment
          ? current.count + 1
          : (current.count - 1).clamp(0, current.count),
    );
    await counter.save(next);
    await HomeWidgets.refresh();
    await TasbihLiveNotification().show(next);
    return true;
  }
}

@immutable
class TasbihLiveContent {
  const TasbihLiveContent({
    required this.title,
    required this.body,
    required this.plus,
    required this.undo,
    required this.percent,
    this.doneTitle = '',
    this.doneBody = '',
  });

  /// Text of the one-off "target reached" alert.
  final String doneTitle;
  final String doneBody;
  final String title;
  final String body;
  final String plus;
  final String undo;
  final double percent;
}
