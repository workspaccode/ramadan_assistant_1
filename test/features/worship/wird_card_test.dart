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
import 'package:ramadan_assistant/features/worship/data/worship_repository.dart';
import 'package:ramadan_assistant/features/worship/domain/worship_models.dart';
import 'package:ramadan_assistant/features/worship/presentation/worship_cubit.dart';
import 'package:ramadan_assistant/features/worship/presentation/worship_screen.dart';
import 'package:ramadan_assistant/features/worship/presentation/worship_strings.dart';
import '../../support/real_shadows.dart';

/// The v4 wird card: numbered page cells, khatma progress, and the
/// open-then-confirm order. Confirming fills the cells.
void main() {
  setUpAll(() async {
    final fonts = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
    await fonts.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  for (final locale in ['ar', 'en', 'ur']) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('wird $locale dark=$dark scale=$scale', (tester) async {
          tester.view.physicalSize = Size(scale > 1 ? 320 : 390, 1200);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final copy = worshipCopy[locale]!;

          final database = AppDatabase.forTesting(NativeDatabase.memory());
          final repository = WorshipRepository(DriftDocumentStore(database));
          final cubit = WorshipCubit(repository);
          await tester.runAsync(
            () => repository.savePlan(
              const WirdPlan(dailyPages: 10, nextPage: 242),
            ),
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
              home: RepaintBoundary(
                key: boundary,
                child: WorshipScreen(cubit: cubit),
              ),
            ),
          );
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();
          await tester.tap(find.widgetWithText(Tab, copy['worship_wird']!));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // Ten numbered cells from 242 and the khatma at page 241 (40%).
          expect(find.text(localizeDigits('242', locale)), findsOneWidget);
          expect(find.text(localizeDigits('251', locale)), findsOneWidget);
          expect(find.text(locale == 'ar' ? '٤٠٪' : '40%'), findsOneWidget);

          final confirm = find.text(copy['worship_confirm_reading']!);
          await tester.ensureVisible(confirm);
          await tester.tap(confirm);
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final saved = await tester.runAsync(repository.load);
          expect(saved!.completion?.pages, 10);
          // After confirming, the khatma reaches page 251 (42%).
          expect(find.text(locale == 'ar' ? '٤٢٪' : '42%'), findsOneWidget);

          if (locale == 'ar' &&
              scale == 1 &&
              const bool.fromEnvironment('CAPTURE_UI')) {
            await tester.drag(
              find.byType(Scrollable).last,
              const Offset(0, 600),
            );
            await tester.pumpAndSettle();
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
                'report/ui/wird/wird-${dark ? 'dark' : 'light'}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(png!.buffer.asUint8List());
              image.dispose();
            });
            await hideRealShadows(tester);
          }
          await tester.pumpWidget(const SizedBox());
          await tester.runAsync(() async {
            await cubit.close();
            await database.close();
          });
        });
      }
    }
  }
}
