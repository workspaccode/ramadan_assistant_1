import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/features/umrah/data/sai_motion_data.dart';
import 'package:ramadan_assistant/features/umrah/domain/umrah_models.dart';
import 'package:ramadan_assistant/features/umrah/presentation/sai_motion_cubit.dart';
import 'package:ramadan_assistant/features/umrah/presentation/umrah_cubit.dart';
import 'package:tawabti_motion/tawabti_motion.dart';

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

class _Steps implements StepSource {
  final controller = StreamController<StepReading>.broadcast();
  int listens = 0;
  @override
  Stream<StepReading> readings() {
    listens++;
    return controller.stream;
  }
}

class _Store implements SaiMotionStore {
  Map<String, Object?>? data;
  @override
  Future<Map<String, Object?>?> load() async => data;
  @override
  Future<void> save(Map<String, Object?> value) async => data = value;
}

final _started = DateTime(2026, 12, 9, 20);
const _sai = UmrahStage.sai;

/// A pilgrim walking with the phone: steps at 110 a minute, 0.68 m each,
/// on a clock the test moves.
class _Pilgrim {
  _Pilgrim(this.steps);
  final _Steps steps;
  DateTime now = DateTime(2026, 12, 9, 21);
  int total = 9000;

  Future<void> walk(double metres) async {
    final count = (metres / 0.68).round();
    for (var i = 0; i < count; i++) {
      now = now.add(const Duration(microseconds: 545455));
      total++;
      steps.controller.add(
        StepReading(Duration(milliseconds: now.millisecondsSinceEpoch), total),
      );
    }
    await pumpEventQueue();
  }

  /// Stands still; the cubit's ticker sees the time pass.
  Future<void> stand(Duration time) async {
    now = now.add(time);
    await Future<void>.delayed(const Duration(milliseconds: 30));
  }
}

void main() {
  late _Umrah data;
  late UmrahCubit umrah;
  late _Steps steps;
  late _Store store;
  late _Pilgrim pilgrim;
  late SaiMotionCubit motion;
  var granted = true;

  Future<void> open(UmrahProgress progress) async {
    data = _Umrah(progress);
    umrah = UmrahCubit(data);
    await umrah.load();
    motion = SaiMotionCubit(
      umrah: umrah,
      steps: steps,
      store: store,
      requestPermission: () async => granted,
      clock: () => pilgrim.now,
      tickEvery: const Duration(milliseconds: 5),
    );
    await motion.load();
  }

  setUp(() {
    steps = _Steps();
    store = _Store();
    pilgrim = _Pilgrim(steps);
    granted = true;
  });

  tearDown(() async {
    await motion.close();
    await umrah.close();
  });

  test(
    'Off until the pilgrim turns it on; no permission, no tracking',
    () async {
      await open(UmrahProgress(stage: _sai, startedAt: _started));
      expect(motion.state.status, SaiMotionStatus.off);
      expect(steps.listens, 0);

      granted = false;
      await motion.setEnabled(true);
      expect(motion.state.status, SaiMotionStatus.denied);
      expect(steps.listens, 0);
    },
  );

  test('Turned on before sa\'i, it starts when sa\'i does', () async {
    await open(
      UmrahProgress(stage: UmrahStage.afterTawaf, startedAt: _started),
    );
    await motion.setEnabled(true);
    expect(motion.state.status, SaiMotionStatus.waiting);
    expect(steps.listens, 0);

    await umrah.finishStage();
    await pumpEventQueue();
    expect(motion.state.status, SaiMotionStatus.active);
    expect(steps.listens, 1);
    expect(store.data?['enabled'], isTrue);
  });

  test('Laps confirmed on the big button teach it; cues from lap 3', () async {
    await open(UmrahProgress(stage: _sai, startedAt: _started));
    await motion.setEnabled(true);
    await pilgrim.walk(1); // The counter's first reading: the baseline.

    // Lap 1, with the walk to Safa in it: teaches nothing.
    await pilgrim.walk(150 + 394.5);
    await pilgrim.stand(const Duration(seconds: 20));
    expect(motion.state.cue, isNull);
    expect(motion.state.learning, isFalse);
    await umrah.completeRound();
    await pumpEventQueue();
    expect(motion.state.learning, isTrue);

    // Lap 2 teaches the stride.
    await pilgrim.walk(394.5);
    await pilgrim.stand(const Duration(seconds: 20));
    expect(motion.state.cue, isNull);
    await umrah.completeRound();
    await pumpEventQueue();
    expect(motion.state.calibrated, isTrue);

    // Lap 3: no cue at a crowd halt; a cue at the dua on Marwa.
    await pilgrim.walk(150);
    await pilgrim.stand(const Duration(seconds: 30));
    expect(motion.state.cue, isNull);
    expect(motion.state.progress, closeTo(0.38, 0.03));
    await pilgrim.walk(394.5 - 150);
    await pilgrim.stand(const Duration(seconds: 10));
    expect(motion.state.cue, LapCue.arrived);

    // The big button answers the cue.
    await umrah.completeRound();
    await pumpEventQueue();
    expect(umrah.state.progress.saiLaps, 3);
    expect(motion.state.cue, isNull);
    expect(motion.state.progress, 0);
  });

  test(
    'Turned on mid-lap: that lap teaches nothing; "not yet" holds',
    () async {
      await open(UmrahProgress(stage: _sai, saiLaps: 2, startedAt: _started));
      await motion.setEnabled(true);
      await pilgrim.walk(1);

      // Part of lap 3 only: its start is unknown, so it can't teach.
      await pilgrim.walk(200);
      await umrah.completeRound();
      await pumpEventQueue();
      expect(motion.state.calibrated, isFalse);

      // Lap 4, seen from its start, teaches.
      await pilgrim.walk(394.5);
      await umrah.completeRound();
      await pumpEventQueue();
      expect(motion.state.calibrated, isTrue);

      await pilgrim.walk(380);
      await pilgrim.stand(const Duration(seconds: 10));
      expect(motion.state.cue, LapCue.arrived);
      motion.dismissCue();
      expect(motion.state.cue, isNull);
      expect(umrah.state.progress.saiLaps, 4, reason: 'the lap stays open');
    },
  );

  test('Kept across a restart of the app for the same Umrah', () async {
    await open(UmrahProgress(stage: _sai, startedAt: _started));
    await motion.setEnabled(true);
    await pilgrim.walk(1);
    await pilgrim.walk(400);
    await umrah.completeRound();
    await pumpEventQueue();
    await pilgrim.walk(394.5);
    await umrah.completeRound();
    await pumpEventQueue();
    await pilgrim.walk(100);
    await motion.close();
    await umrah.close();

    await open(data.saved);
    expect(motion.state.status, SaiMotionStatus.active);
    expect(motion.state.calibrated, isTrue);
    expect(motion.state.progress, closeTo(100 / 394.5, 0.02));
  });

  test('A different Umrah starts afresh', () async {
    await open(UmrahProgress(stage: _sai, startedAt: _started));
    await motion.setEnabled(true);
    await pilgrim.walk(1);
    await pilgrim.walk(400);
    await umrah.completeRound();
    await pumpEventQueue();
    await pilgrim.walk(394.5);
    await umrah.completeRound();
    await pumpEventQueue();
    await motion.close();
    await umrah.close();

    await open(
      UmrahProgress(
        stage: _sai,
        startedAt: _started.add(const Duration(days: 30)),
      ),
    );
    expect(motion.state.calibrated, isFalse);
  });

  test('A phone without a step counter says so and stops', () async {
    await open(UmrahProgress(stage: _sai, startedAt: _started));
    await motion.setEnabled(true);
    steps.controller.addError(PlatformException(code: 'no_step_counter'));
    await pumpEventQueue();
    expect(motion.state.status, SaiMotionStatus.unsupported);
  });

  test('Leaving sa\'i stops listening; turning it off forgets', () async {
    await open(UmrahProgress(stage: _sai, saiLaps: 6, startedAt: _started));
    await motion.setEnabled(true);
    expect(steps.controller.hasListener, isTrue);

    await umrah.completeRound(); // The seventh lap: on to closing.
    await pumpEventQueue();
    expect(steps.controller.hasListener, isFalse);
    expect(motion.state.status, SaiMotionStatus.waiting);

    await motion.setEnabled(false);
    expect(motion.state.status, SaiMotionStatus.off);
    expect(store.data?['enabled'], isFalse);
  });
}
