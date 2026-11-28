import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/features/umrah/data/umrah_live_notification.dart';
import 'package:ramadan_assistant/features/umrah/domain/umrah_live.dart';
import 'package:ramadan_assistant/features/umrah/domain/umrah_models.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_cubit.dart';

class _Memory implements UmrahData {
  _Memory([this.saved = const UmrahProgress()]);
  UmrahProgress saved;
  bool fail = false;

  @override
  Future<UmrahProgress> load() async => saved;
  @override
  Future<void> save(UmrahProgress progress) async {
    if (fail) throw StateError('disk full');
    saved = progress;
  }

  @override
  Future<void> clear() async => saved = const UmrahProgress();
}

class _Surface implements UmrahLiveSurface {
  bool enabled = true;
  final shown = <UmrahProgress>[];
  int clears = 0;
  final changes = StreamController<void>.broadcast();

  @override
  Future<bool> isEnabled() async => enabled;
  @override
  Future<void> setEnabled(bool value) async => enabled = value;
  @override
  Future<void> show(UmrahProgress progress) async => shown.add(progress);
  @override
  Future<void> clear() async => clears++;
  @override
  Stream<void> get externalChanges => changes.stream;
}

final _tawaf = UmrahProgress(
  stage: UmrahStage.tawaf,
  startedAt: DateTime.utc(2026, 11, 28, 8),
);

void main() {
  group('lock-screen / watch surface', () {
    test('mirrors every saved step and nothing that failed to save', () async {
      final data = _Memory(_tawaf);
      final live = _Surface();
      final cubit = UmrahCubit(data, live: live);
      await cubit.load();
      expect(live.shown.last.tawafRounds, 0);

      await cubit.completeRound();
      await pumpEventQueue();
      expect(live.shown.last.tawafRounds, 1);

      data.fail = true;
      await cubit.completeRound();
      await pumpEventQueue();
      expect(live.shown.last.tawafRounds, 1, reason: 'unsaved step not shown');
      expect(cubit.state.saveFailed, isTrue);

      data.fail = false;
      await cubit.retry();
      await pumpEventQueue();
      expect(data.saved.tawafRounds, 2);
      expect(live.shown.last.tawafRounds, 2);
      expect(cubit.state.saveFailed, isFalse);
      await cubit.close();
    });

    test('a step taken on the watch reloads the open screen', () async {
      final data = _Memory(_tawaf);
      final live = _Surface();
      final cubit = UmrahCubit(data, live: live);
      await cubit.load();

      data.saved = data.saved.completeRound().completeRound();
      live.changes.add(null);
      await pumpEventQueue();
      expect(cubit.state.progress.tawafRounds, 2);
      await cubit.close();
    });

    test('switching off clears the surface and is remembered', () async {
      final live = _Surface();
      final cubit = UmrahCubit(_Memory(_tawaf), live: live);
      await cubit.load();
      expect(cubit.state.liveEnabled, isTrue);

      await cubit.setLiveEnabled(false);
      expect(cubit.state.liveEnabled, isFalse);
      expect(live.enabled, isFalse);
      expect(live.clears, 1);
      await cubit.close();
    });

    test('a new Umrah resets the surface (lock screen and widget)', () async {
      final live = _Surface();
      final cubit = UmrahCubit(_Memory(_tawaf), live: live);
      await cubit.load();
      await cubit.restart();
      await pumpEventQueue();
      // An idle progress: the adapter removes the notification and shows the
      // widget's idle state.
      expect(live.shown.last, const UmrahProgress());
      expect(live.shown.last.isLive, isFalse);
      await cubit.close();
    });
  });

  group('surface button', () {
    test('advances counted and confirm-only stages alike', () {
      expect(_tawaf.advance().tawafRounds, 1);
      final after = const UmrahProgress(stage: UmrahStage.afterTawaf);
      expect(after.advance().stage, UmrahStage.sai);
      final closing = const UmrahProgress(stage: UmrahStage.closing);
      expect(closing.advance().stage, UmrahStage.done);
      expect(const UmrahProgress().advance(), const UmrahProgress());
    });

    test('is shown only while a rite is in progress', () {
      expect(const UmrahProgress().isLive, isFalse);
      expect(_tawaf.isLive, isTrue);
      expect(const UmrahProgress(stage: UmrahStage.done).isLive, isFalse);
    });
  });

  group('notification content', () {
    test('Arabic tawaf shows the next round in Arabic digits', () {
      final p = _tawaf.completeRound().completeRound().completeRound();
      final c = UmrahLiveNotification.liveContent(p, 'ar');
      expect(c.title, 'الطواف · الشوط ٤ من ٧');
      expect(c.action, 'أتممت الشوط');
      expect(c.percent, closeTo(3 / 7 * 100, .001));
      expect(c.canUndo, isTrue);
    });

    test('first round cannot be undone; sa\'i reads in English', () {
      expect(UmrahLiveNotification.liveContent(_tawaf, 'ar').canUndo, isFalse);
      final sai = const UmrahProgress(stage: UmrahStage.sai, saiLaps: 2);
      final c = UmrahLiveNotification.liveContent(sai, 'en');
      expect(c.title, "Sa'i · lap 3 of 7");
      expect(c.undo, 'Undo');
    });
  });
}
