import 'package:flutter/services.dart';

/// The phone, as far as adding widgets is concerned.
class WidgetDevice {
  const WidgetDevice({
    required this.manufacturer,
    required this.brand,
    required this.sdk,
    required this.pinSupported,
  });

  /// Lower-case `Build.MANUFACTURER`, e.g. "samsung", "xiaomi", "honor".
  final String manufacturer;
  final String brand;
  final int sdk;

  /// Whether the launcher says it can add a widget for the app.
  final bool pinSupported;
}

/// One of the app's widgets, as the launcher knows it.
class WidgetInfo {
  const WidgetInfo({required this.label, required this.placed});

  /// The name the launcher's widget picker shows, in the phone's language.
  final String label;

  /// How many copies are on the home screen right now.
  final int placed;
}

/// Tawabti's Android home-screen widgets: redraw them, and add them to the
/// home screen from inside the app.
///
/// Every call is safe on any platform and in tests: where widgets do not
/// exist the calls do nothing and report "unsupported".
class TawabtiWidgets {
  static const _channel = MethodChannel('app.tawabti/widgets');

  /// Redraws the widgets after their data changed (callable from any engine).
  static Future<void> refresh() async {
    try {
      await _channel.invokeMethod<void>('refresh');
    } on MissingPluginException {
      /* Not Android, or a test: there are no widgets to redraw. */
    } on PlatformException {
      /* A widget refresh must never break the action that triggered it. */
    }
  }

  static Future<WidgetDevice?> device() async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>('device');
      if (map == null) return null;
      return WidgetDevice(
        manufacturer: map['manufacturer'] as String? ?? '',
        brand: map['brand'] as String? ?? '',
        sdk: map['sdk'] as int? ?? 0,
        pinSupported: map['pinSupported'] == true,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// [name] is the widget's Android class name, e.g. "TasbihWidget".
  static Future<WidgetInfo?> info(String name) async {
    try {
      final map = await _channel.invokeMapMethod<String, Object?>('info', {
        'name': name,
      });
      if (map == null) return null;
      return WidgetInfo(
        label: map['label'] as String? ?? '',
        placed: map['placed'] as int? ?? 0,
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Asks the launcher to add the widget. `true` only means the launcher
  /// accepted the request; compare [info]'s `placed` afterwards to know
  /// whether the widget actually arrived.
  static Future<bool> requestPin(String name) async {
    try {
      return await _channel.invokeMethod<bool>('pin', {'name': name}) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Opens the system page for this app (e.g. Xiaomi's "Home screen
  /// shortcuts" permission lives there).
  static Future<void> openAppSettings() async {
    try {
      await _channel.invokeMethod<void>('openAppSettings');
    } on MissingPluginException {
      /* Nothing to open. */
    } on PlatformException {
      /* Nothing to open. */
    }
  }
}
