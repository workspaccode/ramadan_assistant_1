import 'dart:async';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../../core/di/service_locator.dart';
import '../../core/persistence/document_store.dart';
import '../../core/persistence/drift_document_store.dart';
import '../../core/platform/home_widgets.dart';
import '../../data/local/database/app_database.dart';
import '../umrah/data/umrah_live_notification.dart';
import '../worship/data/worship_repository.dart';
import '../worship/domain/worship_models.dart';

/// Steps sent from the Wear OS watch that need the app's own Dart logic.
///
/// The tasbih count is plain data, so the phone's native bridge stores it
/// directly; an Umrah step must go through the repository (revisions, sync
/// queue), so it runs here — on the open app's engine when there is one, or
/// in a short-lived background engine started by the bridge
/// ([wearActionMain]).
class WearActions {
  static const umrahRound = 'umrah.round';
  static const umrahUndo = 'umrah.undo';

  /// `prayer.done|<fajr…isha>|<yyyy-MM-dd>`.
  static const prayerDone = 'prayer.done';

  /// `wird.done|<yyyy-MM-dd>`.
  static const wirdDone = 'wird.done';

  /// Fires after a watch step changed the day (prayers, wird), so open
  /// screens can reload.
  static final changes = StreamController<String>.broadcast();

  /// The open app's channel: the native bridge forwards watch steps here.
  static const channel = MethodChannel('app.tawabti/wear');

  static Future<void> apply(String action) async {
    final parts = action.split('|');
    try {
      switch (parts.first) {
        case umrahRound:
          await UmrahLiveNotification.applyStep(forward: true);
        case umrahUndo:
          await UmrahLiveNotification.applyStep(forward: false);
        case prayerDone when parts.length == 3:
          final prayer = ObligatoryPrayer.values
              .where((p) => p.name == parts[1])
              .firstOrNull;
          if (prayer == null) return;
          // The same record the phone's «صلّيت» writes.
          await WorshipRepository(
            _store(),
          ).recordPrayer(prayer, PrayerStatus.completed, day: parts[2]);
          if (parts[2] == worshipDay(DateTime.now())) {
            await HomeWidgets.markPrayerDone(prayer.name);
          }
          changes.add(action);
        case wirdDone when parts.length == 2:
          // Only today's wird can be completed (as on the phone).
          await WorshipRepository(_store()).completeWird(day: parts[1]);
          await HomeWidgets.markWirdDone(parts[1]);
          changes.add(action);
        default:
          debugPrint('Unknown watch action: $action');
      }
    } catch (e) {
      // Refused (e.g. a day that is not today): the watch shows the phone's
      // state again on the next sync, so nothing is left half-done.
      debugPrint('Watch action failed ($action): $e');
      await HomeWidgets.refresh();
    }
  }

  static DocumentStore _store() => sl.isRegistered<DocumentStore>()
      ? sl<DocumentStore>()
      : DriftDocumentStore(AppDatabase());

  /// Called once by the running app so watch steps reach its open screens.
  static void listen() {
    channel.setMethodCallHandler((call) async {
      if (call.method == 'action') await apply(call.arguments as String);
    });
  }
}

/// Entry point of the background engine the phone's watch bridge starts
/// when the app is not running. Applies one step, then lets the bridge
/// shut the engine down.
@pragma('vm:entry-point')
Future<void> wearActionMain(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    if (args.isNotEmpty) await WearActions.apply(args.first);
  } finally {
    try {
      await const MethodChannel(
        'app.tawabti/wear_headless',
      ).invokeMethod<void>('done');
    } on MissingPluginException {
      /* Started outside the bridge (tests). */
    }
  }
}
