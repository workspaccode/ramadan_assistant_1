import 'step_reading.dart';
import 'stride.dart';

/// What the pilgrim is doing right now.
enum Motion { stopped, walking, jogging }

/// A hint that the current lap may be over. The pilgrim always decides:
/// the tracker never closes a lap by itself.
enum LapCue {
  /// Far enough for a lap, and standing still, as people do on Safa and
  /// Marwa to face the Kaaba and make dua.
  arrived,

  /// Well past a lap without stopping: they likely turned straight back.
  passed,
}

class SaiConfig {
  const SaiConfig({
    this.lapMetres = 394.5,
    this.stopAfter = const Duration(seconds: 4),
    this.dwell = const Duration(seconds: 6),
    this.arriveAt = 0.9,
    this.passedAt = 1.2,
    this.jogCadence = 140,
    this.cadenceWindow = const Duration(seconds: 6),
    this.slowestStep = const Duration(milliseconds: 1200),
    this.typicalStep = const Duration(milliseconds: 545),
    this.cueGap = 0.1,
    this.plausibleScale = (0.6, 1.6),
    this.stride = const StrideModel(),
  });

  /// One way between the hills. The General Presidency gives 394 m and
  /// 2,761.5 m for the seven laps, which is 394.5 m a lap.
  final double lapMetres;

  /// No new step for this long means standing still.
  final Duration stopAfter;

  /// How long to stand still, counted from the last step, before
  /// [LapCue.arrived]. Short crowd halts end sooner than a dua.
  final Duration dwell;

  /// Share of a lap after which a stop counts as arriving.
  final double arriveAt;

  /// Share of a lap after which walking on counts as [LapCue.passed].
  final double passedAt;

  /// Steps a minute from which the pace is a jog.
  final double jogCadence;

  /// Recent span the cadence is measured over.
  final Duration cadenceWindow;

  /// No real step is slower than this. Steps spread wider than this came
  /// after a pause (a stop, or the app was closed), not from a crawl.
  final Duration slowestStep;

  /// The pace assumed for steps whose own timing is unknown: after a pause,
  /// or with no time between readings.
  final Duration typicalStep;

  /// After a dismissed cue, this share of a lap must be walked before the
  /// next one.
  final double cueGap;

  /// A confirmed lap teaches the person's stride only if it puts them within
  /// this factor of the generic model. Outside it, the lap was likely
  /// confirmed early or late, and it is left out.
  final (double, double) plausibleScale;

  final StrideModel stride;
}

/// Follows one Sa'i from step-counter readings alone: no map, no location.
///
/// Every step adds its length at the pace it was taken, so a harwala and a
/// walk both count as the ground they cover. A confirmed lap fits the
/// generic stride to the pilgrim, and each later lap refines it (the median,
/// so one mistimed confirmation doesn't spoil it). Until then there are no
/// cues, only a rough [progress].
///
/// Only a lap whose start the tracker saw can teach it: one that began when
/// the previous lap was confirmed. The first lap never does, because the
/// tracker starts before the pilgrim reaches Safa (the walk from the Maqam
/// counts into it). So cues begin on the third lap.
///
/// Feed it [add] for each reading and [tick] while no readings come, so a
/// stop is noticed. Lap numbers stay with the app; this only says how far
/// into the current lap the pilgrim seems to be.
class SaiTracker {
  SaiTracker({this.config = const SaiConfig()});

  final SaiConfig config;

  StepReading? _last;
  Duration? _lastStepAt;
  Duration _now = Duration.zero;

  /// Generic metres walked in the current lap.
  double _raw = 0;

  /// Generic metres of each confirmed lap.
  final List<double> _laps = [];

  /// What each confirmation carried into the next lap, for [undoLap].
  final List<double> _carried = [];

  /// Whether each confirmed lap started where the tracker saw it start.
  final List<bool> _learned = [];

  /// Whether the current lap began at a confirmation the tracker saw.
  bool _startKnown = false;

  /// [_raw] when the last cue was dismissed.
  double? _dismissedAt;

  /// Recent step bursts for the cadence: (end, steps, effective time).
  final List<(Duration, int, Duration)> _recent = [];

  /// Laps confirmed so far.
  int get confirmedLaps => _laps.length;

  /// Whether a confirmed lap has fitted the stride to this person.
  bool get calibrated => _scale != null;

  /// Whether the current lap, once confirmed, will teach the stride.
  bool get learnsThisLap => _startKnown;

  /// Metres into the current lap.
  double get distance => _raw * (_scale ?? 1);

  /// Share of a lap walked so far; past 1 when they kept going.
  double get progress => distance / config.lapMetres;

  Motion get motion {
    final lastStep = _lastStepAt;
    if (lastStep == null || _now - lastStep > config.stopAfter) {
      return Motion.stopped;
    }
    return cadence >= config.jogCadence ? Motion.jogging : Motion.walking;
  }

  /// How long since the last step, or zero while moving.
  Duration get stoppedFor {
    final lastStep = _lastStepAt;
    if (lastStep == null || motion != Motion.stopped) return Duration.zero;
    return _now - lastStep;
  }

  /// Steps a minute over the recent window; zero when there were none.
  double get cadence {
    var steps = 0;
    var time = Duration.zero;
    for (final (_, n, effective) in _recent) {
      steps += n;
      time += effective;
    }
    if (steps == 0 || time <= Duration.zero) return 0;
    return steps * Duration.microsecondsPerMinute / time.inMicroseconds;
  }

  LapCue? get cue {
    if (!calibrated) return null;
    final dismissed = _dismissedAt;
    if (dismissed != null &&
        _raw < dismissed + config.cueGap * config.lapMetres / _scale!) {
      return null;
    }
    if (progress >= config.passedAt) return LapCue.passed;
    if (progress >= config.arriveAt && stoppedFor >= config.dwell) {
      return LapCue.arrived;
    }
    return null;
  }

  void add(StepReading reading) {
    _advance(reading.at);
    final last = _last;
    _last = reading;
    if (last == null) return; // The baseline: steps before Sa'i don't count.

    // A drop means the counter restarted (a reboot); it counts from zero.
    final steps = reading.total >= last.total
        ? reading.total - last.total
        : reading.total;
    if (steps == 0) return;

    final elapsed = reading.at - last.at;
    final effective =
        elapsed > Duration.zero && elapsed <= config.slowestStep * steps
        ? elapsed
        : config.typicalStep * steps;
    final pace =
        steps * Duration.microsecondsPerMinute / effective.inMicroseconds;
    _raw += steps * config.stride.metresPerStep(pace);
    _lastStepAt = reading.at;
    _recent.add((reading.at, steps, effective));
    _prune();
  }

  /// Moves the clock on while no readings come, so a stop shows.
  void tick(Duration now) {
    _advance(now);
    _prune();
  }

  /// The pilgrim said the current lap is not over yet.
  void dismissCue() => _dismissedAt = _raw;

  /// The pilgrim confirmed the current lap. Ground clearly beyond it (they
  /// walked on before confirming) starts the next lap.
  void confirmLap() {
    final scale = _scale;
    var carry = 0.0;
    if (scale != null && progress > config.passedAt) {
      carry = _raw - config.lapMetres / scale;
    }
    _laps.add(_raw - carry);
    _carried.add(carry);
    _learned.add(_startKnown);
    _raw = carry;
    _startKnown = true;
    _dismissedAt = null;
  }

  /// Takes back the last confirmation: its lap and the steps since join.
  void undoLap() {
    if (_laps.isEmpty) return;
    _raw += _laps.removeLast() - _carried.removeLast();
    _startKnown = _learned.removeLast();
    _dismissedAt = null;
  }

  /// State to keep across an app restart. The step counter keeps counting
  /// while the app is closed, so the next reading picks up the gap.
  Map<String, Object?> toJson() => {
    'raw': _raw,
    'laps': _laps,
    'carried': _carried,
    'learned': _learned,
    'startKnown': _startKnown,
    if (_last case final last?) 'lastMs': last.at.inMilliseconds,
    if (_last case final last?) 'lastTotal': last.total,
  };

  factory SaiTracker.fromJson(
    Map<String, Object?> json, {
    SaiConfig config = const SaiConfig(),
  }) {
    final tracker = SaiTracker(config: config);
    tracker._raw = (json['raw'] as num?)?.toDouble() ?? 0;
    tracker._laps.addAll(_doubles(json['laps']));
    tracker._carried.addAll(_doubles(json['carried']));
    tracker._learned.addAll([
      for (final v in json['learned'] as List? ?? const []) v == true,
    ]);
    while (tracker._carried.length < tracker._laps.length) {
      tracker._carried.add(0);
    }
    while (tracker._learned.length < tracker._laps.length) {
      tracker._learned.add(false);
    }
    tracker._startKnown = json['startKnown'] == true;
    final ms = json['lastMs'] as int?;
    final total = json['lastTotal'] as int?;
    if (ms != null && total != null) {
      final at = Duration(milliseconds: ms);
      tracker._last = StepReading(at, total);
      tracker._now = at;
    }
    return tracker;
  }

  static Iterable<double> _doubles(Object? list) =>
      (list as List? ?? const []).map((v) => (v as num).toDouble());

  /// Fits the generic stride to the person: the median over plausible laps.
  double? get _scale {
    final (low, high) = config.plausibleScale;
    final scales = [
      for (var i = 0; i < _laps.length; i++)
        if (_learned[i] && _laps[i] > 0) config.lapMetres / _laps[i],
    ].where((s) => s >= low && s <= high).toList()..sort();
    if (scales.isEmpty) return null;
    final mid = scales.length ~/ 2;
    return scales.length.isOdd
        ? scales[mid]
        : (scales[mid - 1] + scales[mid]) / 2;
  }

  void _advance(Duration at) {
    if (at > _now) _now = at;
  }

  void _prune() {
    final from = _now - config.cadenceWindow;
    _recent.removeWhere((burst) => burst.$1 < from);
  }
}
