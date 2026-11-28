import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../umrah/data/umrah_live_notification.dart';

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

  /// The open app's channel: the native bridge forwards watch steps here.
  static const channel = MethodChannel('app.tawabti/wear');

  static Future<void> apply(String action) async {
    switch (action) {
      case umrahRound:
        await UmrahLiveNotification.applyStep(forward: true);
      case umrahUndo:
        await UmrahLiveNotification.applyStep(forward: false);
      default:
        debugPrint('Unknown watch action: $action');
    }
  }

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
      await const MethodChannel('app.tawabti/wear_headless')
          .invokeMethod<void>('done');
    } on MissingPluginException {
      /* Started outside the bridge (tests). */
    }
  }
}
