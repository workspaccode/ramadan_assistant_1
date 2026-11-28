import 'package:flutter/services.dart';

/// Redraws Tawabti's Android home-screen widgets after their data changed.
///
/// The widgets read their data from the app's shared preferences; this only
/// tells them to read it again. Safe to call on any platform and from any
/// engine: where widgets do not exist it does nothing.
class TawabtiWidgets {
  static const _channel = MethodChannel('app.tawabti/widgets');

  static Future<void> refresh() async {
    try {
      await _channel.invokeMethod<void>('refresh');
    } on MissingPluginException {
      /* Not Android, or a test: there are no widgets to redraw. */
    } on PlatformException {
      /* A widget refresh must never break the action that triggered it. */
    }
  }
}
