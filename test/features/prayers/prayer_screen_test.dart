import 'dart:io';
import 'dart:ui' as ui;

import 'package:adhan_dart/adhan_dart.dart';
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
import 'package:ramadan_assistant/features/planner/data/document_planner_repository.dart';
import 'package:ramadan_assistant/features/prayers/sun_arc.dart';
import 'package:ramadan_assistant/features/worship/data/worship_repository.dart';
import 'package:ramadan_assistant/features/worship/domain/worship_models.dart';
import 'package:ramadan_assistant/presentation/screens/prayer_times_screen/bloc/prayer_times_state.dart';
import 'package:ramadan_assistant/presentation/screens/prayer_times_screen/widgets/prayer_times_content.dart';
import '../../support/real_shadows.dart';

/// The prayer screen with the sun arc and «صلّيت» circles, backed by the
/// real worship store in memory.
void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final locale in ['ar', 'en', 'ur']) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('$locale dark=$dark scale=$scale: arc, marks, details', (
          tester,
        ) async {
          tester.view.physicalSize = Size(scale > 1 ? 320 : 390, 1400);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);

          final database = AppDatabase.forTesting(NativeDatabase.memory());
          final store = DriftDocumentStore(database);
          final worship = WorshipRepository(store);
          final marks = HomeDayCubit(
            worship: worship,
            planner: DocumentPlannerRepository(store),
            tasbihToday: (_) async => 0,
          );
          final state = PrayerTimesLoaded(
            prayerTimes: PrayerTimes(
              date: DateTime.now(),
              coordinates: Coordinates(30.0444, 31.2357),
              calculationParameters: CalculationMethodParameters.egyptian(),
            ),
            locationName: 'القاهرة',
            currentTime: DateTime.now(),
          );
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
                    child: PrayerTimesContent(state: state, marks: marks),
                  );
                },
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 50)),
          );
          await tester.pump(const Duration(seconds: 1));
          expect(tester.takeException(), isNull);
          expect(find.byType(SunArc), findsOneWidget);

          // The circle marks Fajr; it is stored in the worship record.
          final checks = find.bySemanticsLabel(
            AppLocalizationsLookup.instance.home_prayed,
          );
          expect(checks, findsNWidgets(5));
          await tester.tap(checks.first);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(seconds: 1));
          final saved = await tester.runAsync(
            () => worship.load(day: worshipDay(DateTime.now())),
          );
          expect(saved!.status(ObligatoryPrayer.fajr), PrayerStatus.completed);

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
                'report/ui/prayers/prayers-${dark ? 'dark' : 'light'}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(png!.buffer.asUint8List());
              image.dispose();
            });
            await hideRealShadows(tester);
          }

          // Tapping the row itself still opens the prayer details.
          await tester.tap(find.text('dhuhr'.tr()).last);
          await tester.pump(const Duration(milliseconds: 600));
          expect(find.byType(BottomSheet), findsOneWidget);
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() async {
            await marks.close();
            await database.close();
          });
        });
      }
    }
  }
}
