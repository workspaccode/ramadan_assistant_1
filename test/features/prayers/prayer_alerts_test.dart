import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/features/prayers/prayer_alerts.dart';
import 'package:ramadan_assistant/features/prayers/prayer_alerts_card.dart';
import 'package:ramadan_assistant/features/worship/domain/worship_models.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('PrayerAlerts.plan', () {
    final day = DateTime(2026, 11, 28);
    Map<ObligatoryPrayer, DateTime> times(DateTime d) => {
      ObligatoryPrayer.fajr: d.add(const Duration(hours: 5, minutes: 22)),
      ObligatoryPrayer.dhuhr: d.add(const Duration(hours: 12, minutes: 11)),
      ObligatoryPrayer.asr: d.add(const Duration(hours: 15, minutes: 18)),
      ObligatoryPrayer.maghrib: d.add(const Duration(hours: 17, minutes: 39)),
      ObligatoryPrayer.isha: d.add(const Duration(hours: 19, minutes: 9)),
    };
    final days = [
      times(day),
      times(day.add(const Duration(days: 1))),
      times(day.add(const Duration(days: 2))),
    ];

    test('only future prayers, at their time', () {
      final plan = PrayerAlerts.plan(
        now: day.add(const Duration(hours: 15, minutes: 25)),
        days: days,
        early: 0,
      );
      // Maghrib and Isha today, then five a day for two days.
      expect(plan, hasLength(2 + 5 + 5));
      expect(plan.first.prayer, ObligatoryPrayer.maghrib);
      expect(plan.every((a) => !a.early), isTrue);
    });

    test('heads-up adds an early alert, and only while still ahead', () {
      final plan = PrayerAlerts.plan(
        // 5 minutes before Maghrib: its 10-minute heads-up has passed.
        now: day.add(const Duration(hours: 17, minutes: 34)),
        days: [days.first],
        early: 10,
      );
      final maghrib = plan.where((a) => a.prayer == ObligatoryPrayer.maghrib);
      expect(maghrib.map((a) => a.early), [false]);
      final isha = plan.where((a) => a.prayer == ObligatoryPrayer.isha);
      expect(isha.map((a) => a.early), [true, false]);
      expect(isha.first.at, day.add(const Duration(hours: 18, minutes: 59)));
    });

    test('ids are unique across the three days', () {
      final plan = PrayerAlerts.plan(
        now: day.subtract(const Duration(days: 1)),
        days: days,
        early: 15,
      );
      expect(plan, hasLength(30));
      expect(plan.map((a) => a.id).toSet(), hasLength(30));
    });
  });

  test('texts format times and digits per language', () {
    const texts = PrayerAlertTexts(
      language: 'ar',
      names: {},
      now: 'حان الآن وقت {name}',
      prayed: 'صلّيت',
      am: 'ص',
      pm: 'م',
    );
    expect(texts.time(DateTime(2026, 1, 1, 15, 18)), '٣:١٨ م');
    expect(texts.time(DateTime(2026, 1, 1, 0, 5)), '١٢:٠٥ ص');
    final back = PrayerAlertTexts.fromJson(
      '{"language":"en","names":{"asr":"Asr"},"now":"n","soon":"s",'
      '"prayed":"p","am":"AM","pm":"PM"}',
    )!;
    expect(back.names[ObligatoryPrayer.asr], 'Asr');
    expect(back.time(DateTime(2026, 1, 1, 12, 0)), '12:00 PM');
  });

  test('heads-up title agrees with its number in every language', () {
    PrayerAlertTexts textsIn(String language) => PrayerAlertTexts(
      language: language,
      names: const {},
      now: '',
      prayed: '',
      am: '',
      pm: '',
    );
    final ar = textsIn('ar');
    // 3–10 take the plural, 11 and up the singular.
    expect(ar.soonTitle('العصر', 10), 'العصر بعد ١٠ دقائق');
    expect(ar.soonTitle('العصر', 15), 'العصر بعد ١٥ دقيقة');
    expect(ar.soonTitle('العصر', 30), 'العصر بعد ٣٠ دقيقة');
    expect(ar.soonTitle('العصر', 1), 'العصر بعد دقيقة');
    expect(ar.soonTitle('العصر', 2), 'العصر بعد دقيقتين');
    expect(textsIn('en').soonTitle('Asr', 10), 'Asr in 10 minutes');
    expect(textsIn('en').soonTitle('Asr', 1), 'Asr in 1 minute');
    expect(textsIn('ur').soonTitle('عصر', 15), 'عصر 15 منٹ میں');
    // An unknown language falls back to English rather than throwing.
    expect(textsIn('xx').soonTitle('Asr', 30), 'Asr in 30 minutes');
    for (final minutes in PrayerAlerts.earlyChoices.where((m) => m > 0)) {
      expect(ar.soonTitle('العصر', minutes), isNot(contains('{')));
    }
  });

  test('texts saved by an older version still load', () {
    final old = PrayerAlertTexts.fromJson(
      '{"language":"ar","names":{"asr":"العصر"},"now":"حان الآن وقت {name}",'
      '"soon":"{name} بعد {minutes} دقيقة","prayed":"صلّيت","am":"ص","pm":"م"}',
    )!;
    expect(old.soonTitle('العصر', 10), 'العصر بعد ١٠ دقائق');
  });

  group('PrayerAlertsCard', () {
    setUpAll(() async {
      final font = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });

    for (final locale in ['ar', 'en', 'ur']) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('$locale scale=$scale: off by default, turns on', (
          tester,
        ) async {
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = const Size(320, 900);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          await tester.pumpWidget(
            MaterialApp(
              locale: Locale(locale),
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              theme: AppTheme.getLightTheme(Locale(locale)),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: Builder(
                builder: (context) {
                  AppLocalizationsLookup.init(context);
                  return Scaffold(
                    body: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: PrayerAlertsCard(askPermission: () async => true),
                    ),
                  );
                },
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final toggle = find.byType(Switch);
          expect(tester.widget<Switch>(toggle).value, isFalse);
          expect(find.byType(ChoiceChip), findsNothing);

          await tester.tap(toggle);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(tester.widget<Switch>(toggle).value, isTrue);
          expect(
            find.byType(ChoiceChip),
            findsNWidgets(PrayerAlerts.earlyChoices.length),
          );
          expect(await PrayerAlerts.isEnabled(), isTrue);
          // The background scheduler has the wording it needs.
          final prefs = await SharedPreferences.getInstance();
          expect(prefs.getString(PrayerAlerts.textsKey), isNotNull);
        });
      }
    }

    testWidgets('permission refused: stays off', (tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          theme: AppTheme.getLightTheme(const Locale('en')),
          home: Builder(
            builder: (context) {
              AppLocalizationsLookup.init(context);
              return Scaffold(
                body: PrayerAlertsCard(askPermission: () async => false),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);
      expect(await PrayerAlerts.isEnabled(), isFalse);
    });
  });
}
