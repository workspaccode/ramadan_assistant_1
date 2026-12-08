import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/l10n/arabic_material_localizations.dart';
import 'package:ramadan_assistant/core/models/islamic_occasion.dart';
import 'package:ramadan_assistant/core/platform/feature_platform.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/features/shortcuts/presentation/shortcuts_screen.dart';
import 'package:ramadan_assistant/presentation/screens/notifications_screen/notifications_screen.dart';
import 'package:ramadan_assistant/presentation/widgets/occasion_greeting_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'support/real_shadows.dart';

/// The secondary screens of the design pass (notifications, the occasion
/// greeting and the shortcuts list) at phone width and at 320 px with large
/// text. With CAPTURE_UI the Arabic phone-width frames are written to
/// report/ui/polish/.
void main() {
  const capture = bool.fromEnvironment('CAPTURE_UI');
  const features = MethodChannel('app.tawabti/features');

  setUpAll(() async {
    for (final (family, asset) in [
      ('Cairo', 'assets/fonts/Cairo.ttf'),
      ('AmiriQuran', 'assets/fonts/AmiriQuran-Regular.ttf'),
      ('MaterialIcons', 'fonts/MaterialIcons-Regular.otf'),
    ]) {
      final loader = FontLoader(family)..addFont(rootBundle.load(asset));
      await loader.load();
    }
  });

  setUp(() {
    final now = DateTime.now();
    SharedPreferences.setMockInitialValues({
      'update_history': jsonEncode([
        {
          'type': 'general',
          'category': 'greeting',
          'title': 'رمضان كريم',
          'body': 'تقبّل الله صيامكم وقيامكم.',
          'timestamp': now.subtract(const Duration(days: 3)).toIso8601String(),
        },
        {
          'type': 'general',
          'category': 'maintenance',
          'title': 'صيانة قصيرة',
          'body': 'قد تتأخر المزامنة لبضع دقائق الليلة.',
          'timestamp': now.subtract(const Duration(hours: 5)).toIso8601String(),
        },
        {
          'type': 'update',
          'track': 'manual_update',
          'category': 'manual_update',
          'status': 'pending',
          'title': 'إصدار جديد',
          'body': 'تحسينات في المظهر والأرقام العربية.',
          'timestamp': now
              .subtract(const Duration(minutes: 12))
              .toIso8601String(),
        },
      ]),
    });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          features,
          (call) async => call.method == 'shortcuts.supported' ? true : null,
        );
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(features, null),
  );

  test('duration and "ago" strings agree with their number', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    expect(ar.duration_hours(1), 'ساعة');
    expect(ar.duration_hours(2), 'ساعتان');
    expect(ar.duration_hours(5), '5 ساعات');
    expect(ar.duration_hours(11), '11 ساعة');
    expect(ar.duration_minutes(10), '10 دقائق');
    expect(ar.duration_minutes(12), '12 دقيقة');
    expect(ar.notifications_minutes_ago(12), 'منذ 12 دقيقة');
    expect(ar.notifications_hours_ago(5), 'منذ 5 ساعات');
    final en = lookupAppLocalizations(const Locale('en'));
    expect(en.notifications_hours_ago(1), '1 hour ago');
    expect(en.duration_minutes(12), '12 minutes');
    final ur = lookupAppLocalizations(const Locale('ur'));
    expect(ur.notifications_minutes_ago(12), '12 منٹ پہلے');
  });

  final screens = <String, Widget Function()>{
    'notifications': () => const NotificationsScreen(),
    'greeting': () => Scaffold(
      body: OccasionGreetingDialog(occasion: IslamicOccasion.occasions.first),
    ),
    'shortcuts': () => ShortcutsScreen(platform: FeaturePlatform()),
  };

  for (final entry in screens.entries) {
    for (final (locale, width, scale) in [
      ('ar', 390.0, 1.0),
      ('en', 320.0, 1.6),
      ('ur', 320.0, 1.6),
    ]) {
      for (final dark in [false, true]) {
        testWidgets(
          '${entry.key} $locale ${width.toInt()}px x$scale dark=$dark',
          (tester) async {
            tester.view.physicalSize = Size(width, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final boundary = GlobalKey();
            await tester.pumpWidget(
              MaterialApp(
                locale: Locale(locale),
                supportedLocales: AppLocalizations.supportedLocales,
                localizationsDelegates: appLocalizationsDelegates,
                theme: dark
                    ? AppTheme.getDarkTheme(Locale(locale))
                    : AppTheme.getLightTheme(Locale(locale)),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: Builder(
                  builder: (context) {
                    AppLocalizationsLookup.init(context);
                    return RepaintBoundary(
                      key: boundary,
                      child: entry.value(),
                    );
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            if (capture && locale == 'ar') {
              await showRealShadows(tester);
              await tester.runAsync(() async {
                final rendered =
                    boundary.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary;
                final image = await rendered.toImage(pixelRatio: 2);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final file = File(
                  'report/ui/polish/${entry.key}-${dark ? 'dark' : 'light'}.png',
                );
                await file.parent.create(recursive: true);
                await file.writeAsBytes(bytes!.buffer.asUint8List());
                image.dispose();
              });
              await hideRealShadows(tester);
            }
          },
        );
      }
    }
  }
}
