import 'dart:async';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/l10n/arabic_material_localizations.dart';
import 'package:ramadan_assistant/core/persistence/drift_document_store.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/features/home/home_day_cubit.dart';
import 'package:ramadan_assistant/features/home/today_card.dart';
import 'package:ramadan_assistant/features/planner/data/document_planner_repository.dart';
import 'package:ramadan_assistant/features/planner/domain/planner_event.dart';
import 'package:ramadan_assistant/features/worship/data/worship_repository.dart';
import 'package:ramadan_assistant/features/worship/domain/worship_models.dart';
import '../../support/real_shadows.dart';

void main() {
  group('HomeDayCubit', () {
    late AppDatabase database;
    late WorshipRepository worship;
    late DocumentPlannerRepository planner;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    setUp(() {
      database = AppDatabase.forTesting(NativeDatabase.memory());
      final store = DriftDocumentStore(database);
      worship = WorshipRepository(store);
      planner = DocumentPlannerRepository(store);
    });
    tearDown(() => database.close());

    PlannerEvent event(String id, DateTime localStart) => PlannerEvent(
      id: id,
      title: id,
      startUtc: localStart.toUtc(),
      endUtc: localStart.add(const Duration(hours: 1)).toUtc(),
    );

    test('shows only today\'s appointments, earliest first', () async {
      await planner.save(event('late', today.add(const Duration(hours: 20))));
      await planner.save(event('early', today.add(const Duration(hours: 9))));
      await planner.save(
        event('tomorrow', today.add(const Duration(days: 1, hours: 9))),
      );
      final cubit = HomeDayCubit(
        worship: worship,
        planner: planner,
        tasbihToday: (_) async => 99,
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.events.map((e) => e.id), ['early', 'late']);
      expect(cubit.state.tasbihSaved, 99);
      expect(cubit.state.prayedCount, 0);
    });

    test('«صلّيت» is saved to the worship record and can be undone', () async {
      final cubit = HomeDayCubit(
        worship: worship,
        planner: planner,
        tasbihToday: (_) async => 0,
      );
      addTearDown(cubit.close);
      await cubit.load();

      await cubit.togglePrayer(ObligatoryPrayer.fajr);
      expect(cubit.state.status(ObligatoryPrayer.fajr), PrayerStatus.completed);
      final saved = await worship.load(day: worshipDay(now));
      expect(saved.status(ObligatoryPrayer.fajr), PrayerStatus.completed);

      await cubit.togglePrayer(ObligatoryPrayer.fajr);
      expect(cubit.state.status(ObligatoryPrayer.fajr), PrayerStatus.pending);
    });

    test('a set saved elsewhere shows without a reload', () async {
      final saved = StreamController<int>();
      final cubit = HomeDayCubit(
        worship: worship,
        planner: planner,
        tasbihToday: (_) async => 0,
        tasbihWatch: (_) => saved.stream,
      );
      addTearDown(cubit.close);
      addTearDown(saved.close);
      await cubit.load();
      saved.add(33);
      await pumpEventQueue();
      expect(cubit.state.tasbihSaved, 33);
    });

    test('a failed load is reported, not hidden', () async {
      final cubit = HomeDayCubit(
        worship: worship,
        planner: planner,
        tasbihToday: (_) async => throw StateError('db'),
      );
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.failed, isTrue);
    });
  });

  group('TodayCard', () {
    setUpAll(() async {
      final font = FontLoader('Cairo')
        ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
      await font.load();
      final icons = FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
      await icons.load();
    });

    final day = DateTime(2026, 11, 28);
    DateTime at(int h, int m) => day.add(Duration(hours: h, minutes: m));
    final times = {
      ObligatoryPrayer.fajr: at(4, 52),
      ObligatoryPrayer.dhuhr: at(12, 4),
      ObligatoryPrayer.asr: at(15, 12),
      ObligatoryPrayer.maghrib: at(17, 38),
      ObligatoryPrayer.isha: at(18, 58),
    };
    final state = HomeDayState(
      loading: false,
      worship: WorshipSnapshot(
        day: '2026-11-28',
        plan: const WirdPlan(
          dailyPages: 10,
          nextPage: 242,
          reminderMinute: 20 * 60,
        ),
        prayers: const [
          DailyPrayerRecord(
            day: '2026-11-28',
            prayer: ObligatoryPrayer.fajr,
            status: PrayerStatus.completed,
          ),
          DailyPrayerRecord(
            day: '2026-11-28',
            prayer: ObligatoryPrayer.dhuhr,
            status: PrayerStatus.completed,
          ),
        ],
        voluntary: const [],
        ledger: const [],
      ),
      events: [
        PlannerEvent(
          id: 'meet',
          title: 'اجتماع الفريق',
          startUtc: at(17, 0).toUtc(),
          endUtc: at(18, 0).toUtc(),
          meetUrl: 'https://meet.google.com/abc',
        ),
      ],
      tasbihSaved: 300,
    );

    for (final locale in ['ar', 'en', 'ur']) {
      for (final dark in [false, true]) {
        for (final scale in [1.0, 1.6]) {
          testWidgets(
            '$locale dark=$dark scale=$scale fits and marks prayers',
            (tester) async {
              tester.view.physicalSize = Size(scale > 1 ? 320 : 390, 1100);
              tester.view.devicePixelRatio = 1;
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final toggled = <ObligatoryPrayer>[];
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
                      return Scaffold(
                        body: SingleChildScrollView(
                          child: RepaintBoundary(
                            key: boundary,
                            child: Container(
                              color: Theme.of(context).scaffoldBackgroundColor,
                              padding: const EdgeInsets.all(16),
                              child: TodayCard(
                                state: state,
                                now: at(12, 32),
                                prayerTimes: times,
                                tasbihCurrent: 30,
                                onTogglePrayer: toggled.add,
                                onOpenWird: () {},
                                onOpenWorship: () {},
                                onOpenPlanner: () {},
                                onOpenTasbih: () {},
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              await tester.tap(find.text('asr'.tr()));
              expect(toggled, [ObligatoryPrayer.asr]);
              await tester.pumpAndSettle();

              if (locale == 'ar' &&
                  scale == 1 &&
                  const bool.fromEnvironment('CAPTURE_UI')) {
                await showRealShadows(tester);
                await tester.runAsync(() async {
                  final render =
                      boundary.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary;
                  final image = await render.toImage(pixelRatio: 2);
                  final png = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final file = File(
                    'report/ui/home/today-${dark ? 'dark' : 'light'}.png',
                  );
                  await file.parent.create(recursive: true);
                  await file.writeAsBytes(png!.buffer.asUint8List());
                  image.dispose();
                });
                await hideRealShadows(tester);
              }
            },
          );
        }
      }
    }
  });
}
