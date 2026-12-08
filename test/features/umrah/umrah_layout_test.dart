import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/l10n/arabic_material_localizations.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/features/umrah/domain/umrah_models.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_screen.dart';
import '../../support/real_shadows.dart';

class _Memory implements UmrahData {
  _Memory(this.saved);
  UmrahProgress saved;
  @override
  Future<UmrahProgress> load() async => saved;
  @override
  Future<void> save(UmrahProgress progress) async => saved = progress;
  @override
  Future<void> clear() async => saved = const UmrahProgress();
}

/// Tawaf and sa'i in every language, both themes, a small phone with large
/// text: no overflow. With --dart-define=CAPTURE_UI=true the Arabic renders
/// are written to report/ui/umrah for visual review.
void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  final stages = {
    'tawaf': const UmrahProgress(stage: UmrahStage.tawaf, tawafRounds: 3),
    'sai': const UmrahProgress(
      stage: UmrahStage.sai,
      tawafRounds: 7,
      saiLaps: 1,
    ),
  };
  for (final entry in stages.entries) {
    for (final locale in ['ar', 'en', 'ur']) {
      for (final dark in [false, true]) {
        for (final scale in [1.0, 1.6]) {
          testWidgets('Umrah ${entry.key} $locale dark=$dark scale=$scale fits', (
            tester,
          ) async {
            tester.view.physicalSize = Size(scale > 1 ? 320 : 390, 844);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final cubit = UmrahCubit(_Memory(entry.value));
            addTearDown(cubit.close);
            await cubit.load();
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
                  child: BlocProvider.value(
                    value: cubit,
                    child: const UmrahScreen(),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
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
                  'report/ui/umrah/${entry.key}-${dark ? 'dark' : 'light'}.png',
                );
                await file.parent.create(recursive: true);
                await file.writeAsBytes(png!.buffer.asUint8List());
                image.dispose();
              });
              await hideRealShadows(tester);
            }
            // The guidance below the map must scroll without errors.
            await tester.drag(
              find.byType(ListView).first,
              const Offset(0, -1200),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          });
        }
      }
    }
  }
}
