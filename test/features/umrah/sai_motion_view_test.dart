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
import 'package:ramadan_assistant/features/umrah/data/sai_motion_data.dart';
import 'package:ramadan_assistant/features/umrah/domain/umrah_models.dart';
import 'package:ramadan_assistant/features/umrah/presentation/sai_motion_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_screen.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_strings.dart';
import 'package:tawabti_motion/tawabti_motion.dart';

import '../../support/real_shadows.dart';

class _Umrah implements UmrahData {
  _Umrah(this.saved);
  UmrahProgress saved;
  @override
  Future<UmrahProgress> load() async => saved;
  @override
  Future<void> save(UmrahProgress progress) async => saved = progress;
  @override
  Future<void> clear() async => saved = const UmrahProgress();
}

class _NoSteps implements StepSource {
  @override
  Stream<StepReading> readings() => const Stream.empty();
}

class _NoStore implements SaiMotionStore {
  @override
  Future<Map<String, Object?>?> load() async => null;
  @override
  Future<void> save(Map<String, Object?> data) async {}
}

/// Shows a fixed state: no steps, no timers.
class _Shown extends SaiMotionCubit {
  _Shown(SaiMotionState shown, UmrahCubit umrah)
    : super(
        umrah: umrah,
        steps: _NoSteps(),
        store: _NoStore(),
        requestPermission: () async => true,
      ) {
    emit(shown);
  }
}

const _cue = SaiMotionState(
  status: SaiMotionStatus.active,
  progress: 0.96,
  calibrated: true,
  cue: LapCue.arrived,
);

Future<(UmrahCubit, SaiMotionCubit)> _pump(
  WidgetTester tester, {
  required UmrahProgress progress,
  required SaiMotionState shown,
  String locale = 'ar',
  bool dark = false,
  double scale = 1,
  GlobalKey? boundary,
}) async {
  final umrah = UmrahCubit(_Umrah(progress));
  addTearDown(umrah.close);
  await umrah.load();
  final motion = _Shown(shown, umrah);
  addTearDown(motion.close);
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
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: umrah),
            BlocProvider<SaiMotionCubit>.value(value: motion),
          ],
          child: const UmrahScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (umrah, motion);
}

String _ar(String key, [Map<String, Object> args = const {}]) =>
    umrahTextFor('ar', key, args: args);

void main() {
  setUpAll(() async {
    final font = FontLoader('Cairo')
      ..addFont(rootBundle.load('assets/fonts/Cairo.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  const sai = UmrahProgress(stage: UmrahStage.sai, tawafRounds: 7, saiLaps: 2);

  for (final locale in ['ar', 'en', 'ur']) {
    for (final dark in [false, true]) {
      for (final (size, scale) in [
        (const Size(390, 844), 1.0),
        (const Size(320, 844), 1.6),
        (const Size(320, 568), 1.6), // A short phone: the cue costs the most.
      ]) {
        testWidgets('Sa\'i cue $locale dark=$dark $size scale=$scale fits', (
          tester,
        ) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final boundary = GlobalKey();
          await _pump(
            tester,
            progress: sai,
            shown: _cue,
            locale: locale,
            dark: dark,
            scale: scale,
            boundary: boundary,
          );
          expect(tester.takeException(), isNull);
          // The question and its answer, the big button, both in reach.
          expect(
            find.text(umrahTextFor(locale, 'cue_not_yet')).hitTestable(),
            findsOneWidget,
          );
          expect(
            find
                .text(umrahTextFor(locale, 'complete_round', args: {'n': 3}))
                .hitTestable(),
            findsOneWidget,
          );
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
                'report/ui/umrah/sai-cue-${dark ? 'dark' : 'light'}.png',
              );
              await file.parent.create(recursive: true);
              await file.writeAsBytes(png!.buffer.asUint8List());
              image.dispose();
            });
            await hideRealShadows(tester);
          }
          // The hints row sits at the end of the guidance and scrolls in.
          await tester.scrollUntilVisible(
            find.text(umrahTextFor(locale, 'motion_title')),
            300,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('The cue names the hill the round ends on', (tester) async {
    await _pump(tester, progress: sai, shown: _cue);
    // Round 3 runs Safa to Marwa.
    expect(
      find.text(_ar('cue_arrived', {'hill': _ar('hill_marwa'), 'n': 3})),
      findsOneWidget,
    );
  });

  testWidgets('The big button is the "yes": one button counts a lap', (
    tester,
  ) async {
    final (umrah, _) = await _pump(tester, progress: sai, shown: _cue);
    expect(find.byType(FilledButton), findsNothing);
    await tester.tap(find.text(_ar('complete_round', {'n': 3})));
    await tester.pumpAndSettle();
    expect(umrah.state.progress.saiLaps, 3);
  });

  testWidgets('No cue, no card', (tester) async {
    await _pump(
      tester,
      progress: sai,
      shown: const SaiMotionState(status: SaiMotionStatus.active),
    );
    expect(find.text(_ar('cue_not_yet')), findsNothing);
  });

  testWidgets('The row says what it is doing', (tester) async {
    for (final (shown, key) in [
      (const SaiMotionState(), 'motion_off'),
      (const SaiMotionState(status: SaiMotionStatus.denied), 'motion_denied'),
      (const SaiMotionState(status: SaiMotionStatus.active), 'motion_first'),
      (
        const SaiMotionState(status: SaiMotionStatus.active, learning: true),
        'motion_learning',
      ),
    ]) {
      await tester.pumpWidget(const SizedBox()); // A fresh tree each time.
      await _pump(
        tester,
        progress: const UmrahProgress(stage: UmrahStage.afterTawaf),
        shown: shown,
      );
      expect(find.text(_ar(key)), findsOneWidget, reason: key);
    }
  });
}
