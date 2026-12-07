import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/l10n/arabic_material_localizations.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/features/widgets/home_widgets_section.dart';
import 'package:ramadan_assistant/features/widgets/widget_pin.dart';
import 'package:tawabti_widgets/tawabti_widgets.dart';
import '../../support/real_shadows.dart';

/// A phone whose launcher behaves as told.
class FakePhone implements WidgetPinPort {
  FakePhone({
    this.supported = true,
    this.accepts = true,
    this.maker = 'google',
  });

  final bool supported;
  final bool accepts;
  final String maker;
  final placed = <HomeWidgetKind, int>{};
  final requests = <HomeWidgetKind>[];

  /// Runs when the app asks to pin (e.g. "add one now").
  void Function(HomeWidgetKind kind)? onRequest;

  @override
  Future<WidgetDevice?> device() async => WidgetDevice(
    manufacturer: maker,
    brand: maker,
    sdk: 35,
    pinSupported: supported,
  );

  @override
  Future<WidgetInfo?> info(HomeWidgetKind kind) async =>
      WidgetInfo(label: kind.className, placed: placed[kind] ?? 0);

  @override
  Future<bool> requestPin(HomeWidgetKind kind) async {
    requests.add(kind);
    onRequest?.call(kind);
    return accepts;
  }

  @override
  Future<void> openAppSettings() async {}
}

WidgetPinFlow flowFor(FakePhone phone, Stream<AppLifecycleState> lifecycle) =>
    WidgetPinFlow(
      port: phone,
      poll: const Duration(milliseconds: 10),
      quietTimeout: const Duration(milliseconds: 80),
      dialogGrace: const Duration(milliseconds: 40),
      maxWait: const Duration(seconds: 2),
      lifecycle: lifecycle,
    );

void main() {
  group('WidgetPinFlow', () {
    late StreamController<AppLifecycleState> lifecycle;
    setUp(() => lifecycle = StreamController<AppLifecycleState>.broadcast());
    tearDown(() => lifecycle.close());

    test('unsupported launcher → manual steps, no request sent', () async {
      final phone = FakePhone(supported: false);
      final outcome = await flowFor(
        phone,
        lifecycle.stream,
      ).add(HomeWidgetKind.tasbih);
      expect(outcome, PinOutcome.manual);
      expect(phone.requests, isEmpty);
    });

    test('added once a new copy appears on the home screen', () async {
      final phone = FakePhone();
      phone.onRequest = (kind) => Timer(
        const Duration(milliseconds: 30),
        () => phone.placed[kind] = 1,
      );
      final outcome = await flowFor(
        phone,
        lifecycle.stream,
      ).add(HomeWidgetKind.prayer);
      expect(outcome, PinOutcome.added);
    });

    test('an already placed copy does not count as added', () async {
      final phone = FakePhone()..placed[HomeWidgetKind.wird] = 1;
      final outcome = await flowFor(
        phone,
        lifecycle.stream,
      ).add(HomeWidgetKind.wird);
      expect(outcome, PinOutcome.manual);
    });

    test('launcher accepts but silently does nothing → manual', () async {
      final phone = FakePhone();
      final watch = Stopwatch()..start();
      final outcome = await flowFor(
        phone,
        lifecycle.stream,
      ).add(HomeWidgetKind.umrah);
      expect(outcome, PinOutcome.manual);
      expect(watch.elapsed, lessThan(const Duration(seconds: 1)));
    });

    test('dialog cancelled (app left and came back) → manual', () async {
      final phone = FakePhone();
      phone.onRequest = (_) {
        lifecycle.add(AppLifecycleState.inactive);
        Timer(
          const Duration(milliseconds: 150),
          () => lifecycle.add(AppLifecycleState.resumed),
        );
      };
      final outcome = await flowFor(
        phone,
        lifecycle.stream,
      ).add(HomeWidgetKind.tasbih);
      expect(outcome, PinOutcome.manual);
    });

    test('dialog confirmed → added even after the quiet timeout', () async {
      final phone = FakePhone();
      phone.onRequest = (kind) {
        lifecycle.add(AppLifecycleState.inactive);
        Timer(const Duration(milliseconds: 200), () {
          phone.placed[kind] = 1;
          lifecycle.add(AppLifecycleState.resumed);
        });
      };
      final outcome = await flowFor(
        phone,
        lifecycle.stream,
      ).add(HomeWidgetKind.tasbih);
      expect(outcome, PinOutcome.added);
    });

    test('launcher refuses the request → manual', () async {
      final outcome = await flowFor(
        FakePhone(accepts: false),
        lifecycle.stream,
      ).add(HomeWidgetKind.tasbih);
      expect(outcome, PinOutcome.manual);
    });
  });

  test('picker route by phone maker', () {
    WidgetDevice d(String m) =>
        WidgetDevice(manufacturer: m, brand: m, sdk: 34, pinSupported: true);
    expect(PickerRoute.of(d('honor')), PickerRoute.cards);
    expect(PickerRoute.of(d('huawei')), PickerRoute.cards);
    expect(PickerRoute.of(d('vivo')), PickerRoute.pinch);
    expect(PickerRoute.of(d('xiaomi')), PickerRoute.xiaomi);
    expect(PickerRoute.of(d('samsung')), PickerRoute.longPress);
    expect(PickerRoute.of(null), PickerRoute.longPress);
  });

  group('HomeWidgetsSection', () {
    setUpAll(() async {
      final font = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });

    Widget app({
      required String locale,
      required bool dark,
      required double scale,
      required Widget child,
    }) => MaterialApp(
      locale: Locale(locale),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationsDelegates,
      theme: dark
          ? AppTheme.getDarkTheme(Locale(locale))
          : AppTheme.getLightTheme(Locale(locale)),
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(scale)),
        child: inner!,
      ),
      home: Builder(
        builder: (context) {
          AppLocalizationsLookup.init(context);
          return Scaffold(body: child);
        },
      ),
    );

    for (final locale in ['ar', 'en', 'ur']) {
      for (final dark in [false, true]) {
        for (final scale in [1.0, 1.6]) {
          testWidgets('$locale dark=$dark scale=$scale fits; manual guide', (
            tester,
          ) async {
            tester.view.physicalSize = const Size(320, 1600);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final phone = FakePhone(supported: false, maker: 'xiaomi');
            await tester.pumpWidget(
              app(
                locale: locale,
                dark: dark,
                scale: scale,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: HomeWidgetsSection(flow: WidgetPinFlow(port: phone)),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final add = find.byIcon(Icons.add_to_home_screen_outlined);
            expect(add, findsNWidgets(HomeWidgetKind.values.length));

            await tester.tap(add.first);
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            final loc = tester
                .element(find.byType(HomeWidgetsSection))
                .loc;
            expect(find.text(loc.widgets_guide_title), findsOneWidget);
            // Xiaomi gets the permission hint and the settings shortcut.
            expect(find.text(loc.widgets_open_settings), findsOneWidget);
          });
        }
      }
    }

    // flutter test --dart-define=WIDGET_PREVIEWS=true test/features/widgets
    // writes the launcher picker pictures (previewImage) into res/.
    testWidgets('launcher preview images', (tester) async {
      if (!const bool.fromEnvironment('WIDGET_PREVIEWS')) return;
      const sizes = {
        HomeWidgetKind.prayer: Size(250, 110),
        HomeWidgetKind.tasbih: Size(140, 140),
        HomeWidgetKind.umrah: Size(250, 90),
        HomeWidgetKind.wird: Size(250, 90),
      };
      const folders = {'en': '', 'ar': '-ar', 'ur': '-ur'};
      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final MapEntry(key: locale, value: folder) in folders.entries) {
        for (final dark in [false, true]) {
          for (final MapEntry(key: kind, value: size) in sizes.entries) {
            final boundary = GlobalKey();
            await tester.pumpWidget(
              app(
                locale: locale,
                dark: dark,
                scale: 1,
                child: Align(
                  alignment: Alignment.topLeft,
                  child: RepaintBoundary(
                    key: boundary,
                    child: SizedBox.fromSize(
                      size: size,
                      child: HomeWidgetPreview(kind: kind, dark: dark),
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            await showRealShadows(tester);
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 3);
              final png = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final night = dark ? '-night' : '';
              final file = File(
                'android/app/src/main/res/drawable$folder$night-nodpi/'
                'widget_${kind.name}_preview.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(png!.buffer.asUint8List());
              image.dispose();
            });
            await hideRealShadows(tester);
          }
        }
      }
    });
  });
}
