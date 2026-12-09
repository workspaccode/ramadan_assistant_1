import 'package:tawabti_motion/tawabti_motion.dart';

/// A simulated pilgrim feeding a tracker, step by step, as the phone's step
/// counter would.
class Walker {
  Walker(this.tracker, {this.batch = 1, int startTotal = 5000})
    : _total = startTotal {
    // The counter's first reading is the baseline.
    tracker.add(StepReading(_t, _total));
  }

  final SaiTracker tracker;

  /// Steps per reading: 1 is a reading per step; more is a phone that
  /// delivers the counter in batches.
  final int batch;

  Duration _t = const Duration(seconds: 1);
  int _total;
  int _pending = 0;

  Duration get now => _t;

  /// Walks [metres] with steps of [stride] metres at [cadence] steps a
  /// minute.
  void walk(double metres, {double stride = 0.68, double cadence = 110}) {
    final steps = (metres / stride).round();
    final period = Duration(microseconds: (60e6 / cadence).round());
    for (var i = 0; i < steps; i++) {
      _t += period;
      _total++;
      _pending++;
      if (_pending >= batch) _flush();
    }
    _flush();
  }

  /// The men's harwala between the green markers.
  void jog(double metres) => walk(metres, stride: 1.0, cadence: 165);

  /// Stands still for [time], ticking the tracker every second.
  void stand(Duration time) {
    _flush();
    final end = _t + time;
    while (_t < end) {
      _t += const Duration(seconds: 1);
      if (_t > end) _t = end;
      tracker.tick(_t);
    }
  }

  /// The phone rebooted: the counter starts again from zero.
  void reboot() {
    _flush();
    _total = 0;
  }

  void _flush() {
    if (_pending == 0) return;
    _pending = 0;
    tracker.add(StepReading(_t, _total));
  }
}
