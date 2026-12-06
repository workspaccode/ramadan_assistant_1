import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/core/l10n/arabic_material_localizations.dart';
import 'package:ramadan_assistant/core/persistence/drift_document_store.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/features/umrah/data/umrah_repository.dart';
import 'package:ramadan_assistant/features/umrah/domain/umrah_models.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_screen.dart';

class _Memory implements UmrahData {
  _Memory([this.saved = const UmrahProgress()]);
  UmrahProgress saved;
  bool fail = false;
  int saves = 0;

  @override
  Future<UmrahProgress> load() async => saved;
  @override
  Future<void> save(UmrahProgress progress) async {
    if (fail) throw StateError('disk full');
    saves++;
    saved = progress;
  }

  @override
  Future<void> clear() async => saved = const UmrahProgress();
}

UmrahProgress _repeat(UmrahProgress p, int times) {
  for (var i = 0; i < times; i++) {
    p = p.completeRound();
  }
  return p;
}

void main() {
  group('UmrahProgress', () {
    final started = const UmrahProgress().start(DateTime(2026, 10, 16));

    test('seven tawaf rounds lead to after-tawaf, then sa\'i', () {
      final afterTawaf = _repeat(started, 7);
      expect(afterTawaf.stage, UmrahStage.afterTawaf);
      expect(afterTawaf.tawafRounds, 7);
      expect(afterTawaf.completeRound(), same(afterTawaf));
      final sai = afterTawaf.finishStage();
      expect(sai.stage, UmrahStage.sai);
      final closing = _repeat(sai, 7);
      expect(closing.stage, UmrahStage.closing);
      expect(closing.finishStage().stage, UmrahStage.done);
    });

    test('undo steps back across a finished rite', () {
      final afterTawaf = _repeat(started, 7);
      final back = afterTawaf.undoRound();
      expect(back.stage, UmrahStage.tawaf);
      expect(back.tawafRounds, 6);
      expect(started.undoRound(), same(started));
    });

    test('rounds cannot be counted before starting', () {
      const fresh = UmrahProgress();
      expect(fresh.completeRound(), same(fresh));
      expect(fresh.isStarted, isFalse);
    });
  });

  group('UmrahRepository', () {
    test('a new instance restores the exact round after a restart', () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = DriftDocumentStore(db);
      final progress = _repeat(
        const UmrahProgress().start(DateTime.utc(2026, 10, 16, 8)),
        3,
      );
      await UmrahRepository(store).save(progress);
      final restored = await UmrahRepository(store).load();
      expect(restored, progress);
      await UmrahRepository(store).clear();
      expect(await UmrahRepository(store).load(), const UmrahProgress());
    });

    test('damaged payloads decode to a valid state', () {
      final p = UmrahRepository.decode({
        'stage': 'flying',
        'tawafRounds': 99,
        'saiLaps': 'x',
      });
      expect(p.stage, UmrahStage.conditions);
      expect(p.tawafRounds, 7);
      expect(p.saiLaps, 0);
    });
  });

  group('UmrahCubit', () {
    test('a failed save keeps the previous round on screen', () async {
      final data = _Memory(const UmrahProgress(stage: UmrahStage.tawaf));
      final cubit = UmrahCubit(data);
      addTearDown(cubit.close);
      await cubit.load();
      data.fail = true;
      await cubit.completeRound();
      expect(cubit.state.progress.tawafRounds, 0);
      expect(cubit.state.saveFailed, isTrue);
      data.fail = false;
      await cubit.completeRound();
      expect(cubit.state.progress.tawafRounds, 1);
      expect(cubit.state.saveFailed, isFalse);
    });

    test('a double tap counts one round', () async {
      final data = _Memory(const UmrahProgress(stage: UmrahStage.tawaf));
      final cubit = UmrahCubit(data);
      addTearDown(cubit.close);
      await cubit.load();
      await Future.wait([cubit.completeRound(), cubit.completeRound()]);
      expect(data.saves, 1);
      expect(cubit.state.progress.tawafRounds, 1);
    });
  });

  testWidgets('opens on the saved round and counts the next one', (
    tester,
  ) async {
    final data = _Memory(
      const UmrahProgress(stage: UmrahStage.sai, tawafRounds: 7, saiLaps: 3),
    );
    final cubit = UmrahCubit(data);
    addTearDown(cubit.close);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        theme: AppTheme.getLightTheme(const Locale('en')),
        home: BlocProvider.value(value: cubit, child: const UmrahScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Round 4 of 7'), findsWidgets);
    expect(find.text('From Marwa to Safa'), findsOneWidget);
    await tester.tap(find.text('Round 4 done'));
    await tester.pumpAndSettle();
    expect(data.saved.saiLaps, 4);
    expect(find.text('Round 5 of 7'), findsWidgets);
  });

  testWidgets('conditions screen starts the tawaf', (tester) async {
    final data = _Memory();
    final cubit = UmrahCubit(data);
    addTearDown(cubit.close);
    await cubit.load();
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ar'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: appLocalizationsDelegates,
        theme: AppTheme.getLightTheme(const Locale('ar')),
        home: BlocProvider.value(value: cubit, child: const UmrahScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('الإحرام من الميقات'), findsOneWidget);
    await tester.tap(find.text('ابدأ الطواف'));
    await tester.pumpAndSettle();
    expect(data.saved.stage, UmrahStage.tawaf);
    expect(find.text('الشوط ١ من ٧'), findsWidgets);
  });
}
