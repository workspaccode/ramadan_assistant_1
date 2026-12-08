import 'package:tawabti_motion/tawabti_motion.dart';
import 'package:test/test.dart';

import 'support/walker.dart';

const lap = 394.5;
const dua = Duration(seconds: 20);

/// A woman's lap: one steady walk, no harwala.
void womanLap(Walker w) => w.walk(lap, stride: 0.6, cadence: 105);

/// A man's lap: walking, the harwala between the green markers, walking.
void manLap(Walker w) {
  w.walk(170);
  w.jog(60);
  w.walk(lap - 230);
}

/// From the Maqam to Safa, then the first two laps, each confirmed at the
/// hill after a dua. Lap 1 can't teach (its start is unknown); lap 2 does.
void firstTwoLaps(Walker w, void Function(Walker) lapOf) {
  w.walk(150); // The walk to Safa counts into lap 1.
  lapOf(w);
  w.stand(dua);
  w.tracker.confirmLap();
  expect(w.tracker.calibrated, isFalse, reason: 'lap 1 teaches nothing');
  lapOf(w);
  w.stand(dua);
  w.tracker.confirmLap();
  expect(w.tracker.calibrated, isTrue, reason: 'lap 2 teaches the stride');
}

void main() {
  test('No cue before a lap with a seen start is confirmed', () {
    final w = Walker(SaiTracker());
    w.walk(150);
    womanLap(w);
    w.stand(dua);
    expect(w.tracker.learnsThisLap, isFalse);
    expect(w.tracker.cue, isNull);
    // A rough reading is still there, walk to Safa included.
    expect(w.tracker.progress, closeTo(1.4, 0.3));

    w.tracker.confirmLap();
    expect(w.tracker.calibrated, isFalse);
    expect(w.tracker.learnsThisLap, isTrue);
  });

  group('A woman walking seven laps', () {
    for (final batch in [1, 25]) {
      test('cues at each hill, not at a crowd halt (batch $batch)', () {
        final w = Walker(SaiTracker(), batch: batch);
        firstTwoLaps(w, womanLap);

        for (var n = 3; n <= 7; n++) {
          w.walk(160, stride: 0.6, cadence: 105);
          w.stand(const Duration(seconds: 30)); // The crowd stops her.
          expect(w.tracker.cue, isNull, reason: 'lap $n, mid-way');

          w.walk(lap - 160, stride: 0.6, cadence: 105);
          w.stand(const Duration(seconds: 3));
          expect(w.tracker.cue, isNull, reason: 'lap $n, just arrived');

          w.stand(const Duration(seconds: 10));
          expect(w.tracker.cue, LapCue.arrived, reason: 'lap $n, at dua');
          expect(w.tracker.progress, closeTo(1, 0.05));
          w.tracker.confirmLap();
          expect(w.tracker.progress, 0);
        }
        expect(w.tracker.confirmedLaps, 7);
      });
    }
  });

  test('A man\'s harwala counts as the ground it covers', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, manLap);

    for (var n = 3; n <= 7; n++) {
      w.walk(170);
      expect(w.tracker.motion, Motion.walking);
      w.jog(60);
      expect(w.tracker.motion, Motion.jogging);
      w.walk(lap - 230);
      w.stand(dua);
      expect(w.tracker.cue, LapCue.arrived, reason: 'lap $n');
      expect(w.tracker.progress, closeTo(1, 0.05));
      w.tracker.confirmLap();
    }
  });

  test('A harwala only in later laps (the first was too crowded to jog)', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, (w) => w.walk(lap));

    manLap(w);
    w.stand(dua);
    // Counting steps alone would read 0.95: jogging steps are longer.
    expect(w.tracker.progress, closeTo(1, 0.02));
  });

  test('A tired man who stops jogging, with shorter, slower steps', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, manLap);

    w.walk(lap, stride: 0.58, cadence: 95);
    w.stand(dua);
    expect(w.tracker.cue, LapCue.arrived);
    expect(w.tracker.progress, closeTo(1, 0.1));
  });

  test('Turning straight back reads as passed, and the extra carries on', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, womanLap);

    w.walk(lap + 60, stride: 0.6, cadence: 105);
    expect(w.tracker.cue, isNull, reason: 'not yet 20 % past');
    w.walk(25, stride: 0.6, cadence: 105);
    expect(w.tracker.cue, LapCue.passed);

    w.tracker.confirmLap();
    expect(w.tracker.distance, closeTo(85, 8));
  });

  test('"Not yet" holds the cue back for a tenth of a lap', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, womanLap);

    w.walk(lap - 20, stride: 0.6, cadence: 105);
    w.stand(dua);
    expect(w.tracker.cue, LapCue.arrived);
    w.tracker.dismissCue();
    expect(w.tracker.cue, isNull);

    w.walk(20, stride: 0.6, cadence: 105);
    w.stand(dua);
    expect(w.tracker.cue, isNull, reason: '5 % walked since');

    w.walk(25, stride: 0.6, cadence: 105);
    w.stand(dua);
    expect(w.tracker.cue, LapCue.arrived);
  });

  test('A lap confirmed far too early teaches nothing', () {
    final w = Walker(SaiTracker());
    w.walk(150);
    womanLap(w);
    w.stand(dua);
    w.tracker.confirmLap();

    w.walk(50);
    w.tracker.confirmLap();
    expect(w.tracker.calibrated, isFalse);

    womanLap(w);
    w.stand(dua);
    w.tracker.confirmLap();
    expect(w.tracker.calibrated, isTrue);

    womanLap(w);
    w.stand(dua);
    expect(w.tracker.progress, closeTo(1, 0.05));
  });

  test('Undo joins the lap back to the steps since', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, womanLap);
    w.walk(50, stride: 0.6, cadence: 105);

    w.tracker.undoLap();
    expect(w.tracker.confirmedLaps, 1);
    expect(w.tracker.calibrated, isFalse);
    expect(w.tracker.learnsThisLap, isTrue, reason: 'lap 2 began at lap 1');
    // Uncalibrated again, so the generic stride: a rough figure.
    expect(w.tracker.distance, closeTo(lap + 50, 60));
  });

  test('A reboot mid-lap loses nothing after it', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, womanLap);

    w.walk(200, stride: 0.6, cadence: 105);
    w.reboot();
    w.walk(lap - 200, stride: 0.6, cadence: 105);
    w.stand(dua);
    expect(w.tracker.progress, closeTo(1, 0.05));
    expect(w.tracker.cue, LapCue.arrived);
  });

  test('Steps taken while the app was closed still count', () {
    final w = Walker(SaiTracker());
    firstTwoLaps(w, womanLap);
    w.walk(100, stride: 0.6, cadence: 105);

    final saved = w.tracker.toJson();
    final restored = SaiTracker.fromJson(saved);
    expect(restored.confirmedLaps, 2);
    expect(restored.calibrated, isTrue);
    expect(restored.learnsThisLap, isTrue);
    expect(restored.distance, closeTo(w.tracker.distance, 0.001));

    // Ten minutes later the counter shows 150 more steps.
    final last = StepReading(
      Duration(milliseconds: saved['lastMs']! as int),
      saved['lastTotal']! as int,
    );
    restored.add(
      StepReading(last.at + const Duration(minutes: 10), last.total + 150),
    );
    expect(restored.distance, closeTo(100 + 150 * 0.6, 15));
  });

  test('Motion: walking, jogging, then stopped after a few seconds', () {
    final w = Walker(SaiTracker());
    w.walk(30);
    expect(w.tracker.motion, Motion.walking);
    w.jog(30);
    expect(w.tracker.motion, Motion.jogging);
    w.stand(const Duration(seconds: 2));
    expect(w.tracker.motion, isNot(Motion.stopped));
    w.stand(const Duration(seconds: 3));
    expect(w.tracker.motion, Motion.stopped);
    expect(w.tracker.stoppedFor, const Duration(seconds: 5));
  });
}
