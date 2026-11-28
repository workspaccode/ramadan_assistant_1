import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:tawabti_widgets/tawabti_widgets.dart';

/// The app's Android home-screen widgets (see android/.../widgets/Widgets.kt).
enum HomeWidgetKind {
  prayer('PrayerWidget'),
  tasbih('TasbihWidget'),
  umrah('UmrahWidget'),
  wird('WirdWidget');

  const HomeWidgetKind(this.className);

  /// The provider's Android class name.
  final String className;
}

/// What the add flow needs from the phone; faked in tests.
abstract interface class WidgetPinPort {
  Future<WidgetDevice?> device();
  Future<WidgetInfo?> info(HomeWidgetKind kind);
  Future<bool> requestPin(HomeWidgetKind kind);
  Future<void> openAppSettings();
}

class PluginWidgetPinPort implements WidgetPinPort {
  const PluginWidgetPinPort();
  @override
  Future<WidgetDevice?> device() => TawabtiWidgets.device();
  @override
  Future<WidgetInfo?> info(HomeWidgetKind kind) =>
      TawabtiWidgets.info(kind.className);
  @override
  Future<bool> requestPin(HomeWidgetKind kind) =>
      TawabtiWidgets.requestPin(kind.className);
  @override
  Future<void> openAppSettings() => TawabtiWidgets.openAppSettings();
}

enum PinOutcome {
  /// A new copy is on the home screen.
  added,

  /// The phone can't add it for us, or the request went nowhere: show the
  /// manual steps for this phone.
  manual,
}

/// How to open the widget picker by hand, by phone maker.
enum PickerRoute {
  /// Long-press the home screen → «Widgets» (Pixel, Samsung, Oppo, …).
  longPress,

  /// Honor/Huawei: long-press → «Cards» → «Widgets».
  cards,

  /// Vivo/iQOO: pinch the home screen.
  pinch,

  /// Xiaomi/Redmi/POCO: long-press → «Widgets», and a permission that
  /// silently blocks in-app adding until the user allows it.
  xiaomi;

  static PickerRoute of(WidgetDevice? device) {
    final maker = '${device?.manufacturer ?? ''} ${device?.brand ?? ''}';
    bool has(List<String> names) => names.any(maker.contains);
    if (has(['honor', 'huawei'])) return PickerRoute.cards;
    if (has(['vivo', 'iqoo'])) return PickerRoute.pinch;
    if (has(['xiaomi', 'redmi', 'poco'])) return PickerRoute.xiaomi;
    return PickerRoute.longPress;
  }
}

/// Adds a widget from inside the app on any launcher that allows it, and
/// finds out whether it really arrived.
///
/// Launchers differ: some show a confirmation dialog, some add silently,
/// some (several Xiaomi and Honor builds) accept the request and do nothing,
/// and the success callback is unreliable. So the flow compares how many
/// copies are placed before and after instead of trusting the launcher.
class WidgetPinFlow {
  WidgetPinFlow({
    this.port = const PluginWidgetPinPort(),
    this.poll = const Duration(milliseconds: 500),
    this.quietTimeout = const Duration(seconds: 5),
    this.dialogGrace = const Duration(seconds: 2),
    this.maxWait = const Duration(seconds: 60),
    this._lifecycle,
  });

  final WidgetPinPort port;
  final Duration poll;

  /// No dialog appeared (the app never left the foreground) and nothing was
  /// added within this time: the launcher ignored the request.
  final Duration quietTimeout;

  /// After the user closes the launcher's dialog, how long to wait for the
  /// widget to show up before deciding it was cancelled.
  final Duration dialogGrace;

  /// Upper bound, e.g. while a dialog is left open.
  final Duration maxWait;
  final Stream<AppLifecycleState>? _lifecycle;

  Future<PinOutcome> add(HomeWidgetKind kind) async {
    final device = await port.device();
    if (device == null || !device.pinSupported) return PinOutcome.manual;
    final before = (await port.info(kind))?.placed ?? 0;

    var left = false;
    DateTime? back;
    final lifecycle = _lifecycle ?? _appLifecycle();
    final watch = lifecycle.listen((state) {
      if (state == AppLifecycleState.resumed) {
        if (left) back = DateTime.now();
      } else if (state == AppLifecycleState.paused ||
          state == AppLifecycleState.inactive ||
          state == AppLifecycleState.hidden) {
        left = true;
        back = null;
      }
    });
    try {
      if (!await port.requestPin(kind)) return PinOutcome.manual;
      final started = DateTime.now();
      while (true) {
        await Future<void>.delayed(poll);
        if (((await port.info(kind))?.placed ?? 0) > before) {
          return PinOutcome.added;
        }
        final now = DateTime.now();
        final returned = back;
        if (returned != null && now.difference(returned) >= dialogGrace) {
          return PinOutcome.manual;
        }
        if (!left && now.difference(started) >= quietTimeout) {
          return PinOutcome.manual;
        }
        if (now.difference(started) >= maxWait) return PinOutcome.manual;
      }
    } finally {
      await watch.cancel();
    }
  }

  static Stream<AppLifecycleState> _appLifecycle() {
    late final StreamController<AppLifecycleState> controller;
    AppLifecycleListener? listener;
    controller = StreamController<AppLifecycleState>(
      onListen: () =>
          listener = AppLifecycleListener(onStateChange: controller.add),
      onCancel: () {
        listener?.dispose();
        return controller.close();
      },
    );
    return controller.stream;
  }
}
