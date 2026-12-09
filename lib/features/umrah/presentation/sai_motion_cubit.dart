import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:tawabti_motion/tawabti_motion.dart';

import '../data/sai_motion_data.dart';
import '../domain/umrah_models.dart';
import 'umrah_cubit.dart';

enum SaiMotionStatus {
  /// The pilgrim hasn't turned it on.
  off,

  /// On, waiting for Sa'i to begin.
  waiting,

  /// Following steps during Sa'i.
  active,

  /// The activity permission was refused.
  denied,

  /// This phone has no step counter.
  unsupported,
}

class SaiMotionState {
  const SaiMotionState({
    this.status = SaiMotionStatus.off,
    this.progress = 0,
    this.calibrated = false,
    this.learning = false,
    this.cue,
  });

  final SaiMotionStatus status;

  /// Share of the current lap walked; shown once [calibrated].
  final double progress;

  /// Whether a lap has fitted the stride, so cues can come.
  final bool calibrated;

  /// Whether the current lap will teach the stride once confirmed.
  final bool learning;

  final LapCue? cue;

  bool get on =>
      status == SaiMotionStatus.waiting || status == SaiMotionStatus.active;

  @override
  bool operator ==(Object other) =>
      other is SaiMotionState &&
      other.status == status &&
      other.progress == progress &&
      other.calibrated == calibrated &&
      other.learning == learning &&
      other.cue == cue;

  @override
  int get hashCode => Object.hash(status, progress, calibrated, learning, cue);
}

/// Optional lap hints for Sa'i from the step counter: no map, no location.
///
/// It follows the Umrah cubit, so a lap confirmed anywhere (the big button,
/// the lock screen, the watch) teaches the tracker. It only suggests; a cue
/// is confirmed through [UmrahCubit.completeRound] like any other lap.
class SaiMotionCubit extends Cubit<SaiMotionState> {
  SaiMotionCubit({
    required this._umrah,
    required this._steps,
    required this._store,
    required this._requestPermission,
    DateTime Function()? clock,
    this.tickEvery = const Duration(seconds: 1),
  }) : _clock = clock ?? DateTime.now,
       super(const SaiMotionState());

  final UmrahCubit _umrah;
  final StepSource _steps;
  final SaiMotionStore _store;
  final Future<bool> Function() _requestPermission;
  final DateTime Function() _clock;
  final Duration tickEvery;

  bool _enabled = false;
  SaiTracker? _tracker;

  /// Sa'i laps the tracker has accounted for.
  int? _laps;

  Map<String, Object?>? _saved;
  StreamSubscription<UmrahState>? _umrahChanges;
  StreamSubscription<StepReading>? _readings;
  Timer? _ticker;
  DateTime? _savedAt;

  Future<void> load() async {
    _saved = await _store.load();
    _enabled = _saved?['enabled'] == true;
    _umrahChanges = _umrah.stream.listen(_sync);
    _sync(_umrah.state);
  }

  Future<void> setEnabled(bool on) async {
    if (on && !await _requestPermission()) {
      if (!isClosed) emit(const SaiMotionState(status: SaiMotionStatus.denied));
      return;
    }
    _enabled = on;
    if (!on) _forget();
    await _save();
    if (isClosed) return;
    if (!on) emit(const SaiMotionState());
    _sync(_umrah.state);
  }

  /// "Not yet".
  void dismissCue() {
    _tracker?.dismissCue();
    _publish();
  }

  void _sync(UmrahState umrah) {
    if (isClosed || umrah.loading) return;
    final progress = umrah.progress;
    if (!_enabled) {
      _stop();
      if (state.on) emit(const SaiMotionState());
      return;
    }
    if (progress.stage != UmrahStage.sai) {
      _forget();
      unawaited(_save());
      emit(const SaiMotionState(status: SaiMotionStatus.waiting));
      return;
    }

    final tracker = _tracker ??= _restore(progress) ?? SaiTracker();
    final seen = _laps ?? progress.saiLaps;
    switch (progress.saiLaps - seen) {
      case 0:
        break;
      case 1:
        tracker.confirmLap();
      case -1:
        tracker.undoLap();
      default:
        // Lost track (several laps at once): start over from here.
        _tracker = SaiTracker();
    }
    final changed = _laps != progress.saiLaps;
    _laps = progress.saiLaps;
    if (changed) unawaited(_save());
    _start();
    _publish();
  }

  /// The tracker saved for this same Umrah and lap, if any.
  SaiTracker? _restore(UmrahProgress progress) {
    final saved = _saved;
    _saved = null;
    final json = saved?['tracker'];
    if (json is! Map ||
        saved?['session'] != progress.startedAt?.toIso8601String() ||
        saved?['laps'] != progress.saiLaps) {
      return null;
    }
    return SaiTracker.fromJson(json.cast<String, Object?>());
  }

  void _start() {
    _readings ??= _steps.readings().listen(
      (reading) {
        _tracker?.add(reading);
        _publish();
        _saveNowAndThen();
      },
      onError: (Object error) {
        final unsupported =
            error is PlatformException && error.code == 'no_step_counter';
        _stop();
        if (!isClosed) {
          emit(
            SaiMotionState(
              status: unsupported
                  ? SaiMotionStatus.unsupported
                  : SaiMotionStatus.denied,
            ),
          );
        }
      },
    );
    _ticker ??= Timer.periodic(tickEvery, (_) {
      _tracker?.tick(Duration(milliseconds: _clock().millisecondsSinceEpoch));
      _publish();
    });
  }

  void _stop() {
    unawaited(_readings?.cancel());
    _readings = null;
    _ticker?.cancel();
    _ticker = null;
  }

  void _forget() {
    _stop();
    _tracker = null;
    _laps = null;
  }

  void _publish() {
    final tracker = _tracker;
    if (isClosed || tracker == null || !_enabled) return;
    emit(
      SaiMotionState(
        status: SaiMotionStatus.active,
        // Whole percent: the screen shows no finer, so no needless rebuilds.
        progress: (tracker.progress * 100).floorToDouble() / 100,
        calibrated: tracker.calibrated,
        learning: tracker.learnsThisLap,
        cue: tracker.cue,
      ),
    );
  }

  /// Saves at most every 15 s while walking; lap changes save at once.
  void _saveNowAndThen() {
    final now = _clock();
    final last = _savedAt;
    if (last != null && now.difference(last) < const Duration(seconds: 15)) {
      return;
    }
    unawaited(_save());
  }

  Future<void> _save() async {
    _savedAt = _clock();
    final tracker = _tracker;
    try {
      await _store.save({
        'enabled': _enabled,
        if (tracker != null) ...{
          'tracker': tracker.toJson(),
          'session': _umrah.state.progress.startedAt?.toIso8601String(),
          'laps': _laps,
        },
      });
    } catch (_) {
      // Hints only: a failed save costs the next launch its stride, nothing
      // the pilgrim counted.
    }
  }

  @override
  Future<void> close() async {
    await _umrahChanges?.cancel();
    _stop();
    if (_tracker != null) await _save();
    return super.close();
  }
}
