import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../domain/umrah_live.dart';
import '../domain/umrah_models.dart';

class UmrahState {
  const UmrahState({
    this.progress = const UmrahProgress(),
    this.loading = true,
    this.saveFailed = false,
    this.loadFailed = false,
    this.liveEnabled = false,
  });

  final UmrahProgress progress;
  final bool loading;
  final bool saveFailed;
  final bool loadFailed;

  /// Whether the step is mirrored on the lock screen and a paired watch.
  final bool liveEnabled;

  UmrahState copyWith({
    UmrahProgress? progress,
    bool? loading,
    bool? saveFailed,
    bool? loadFailed,
    bool? liveEnabled,
  }) => UmrahState(
    progress: progress ?? this.progress,
    loading: loading ?? this.loading,
    saveFailed: saveFailed ?? this.saveFailed,
    loadFailed: loadFailed ?? this.loadFailed,
    liveEnabled: liveEnabled ?? this.liveEnabled,
  );
}

/// Saves first, then shows the new step: what is on screen is always what a
/// restart would restore. The optional [UmrahLiveSurface] mirrors each saved
/// step outside the app and reports steps taken from there.
class UmrahCubit extends Cubit<UmrahState> {
  UmrahCubit(this._data, {DateTime Function()? clock, UmrahLiveSurface? live})
    : _clock = clock ?? DateTime.now,
      _live = live,
      super(const UmrahState()) {
    _external = live?.externalChanges.listen((_) => refresh());
  }

  final UmrahData _data;
  final DateTime Function() _clock;
  final UmrahLiveSurface? _live;
  StreamSubscription<void>? _external;
  bool _busy = false;

  /// The last step, kept so the save-failed banner can retry it.
  UmrahProgress Function(UmrahProgress)? _lastMove;

  Future<void> load() async {
    emit(state.copyWith(loading: true, loadFailed: false));
    try {
      final progress = await _data.load();
      final enabled = await _live?.isEnabled() ?? false;
      emit(
        UmrahState(progress: progress, loading: false, liveEnabled: enabled),
      );
      _mirror(progress);
    } catch (_) {
      emit(state.copyWith(loading: false, loadFailed: true));
    }
  }

  /// Reloads silently after a step was taken on the lock screen or watch.
  Future<void> refresh() async {
    if (_busy || isClosed) return;
    try {
      final progress = await _data.load();
      if (!isClosed) emit(state.copyWith(progress: progress));
    } catch (_) {
      /* The next load shows the failure; keep the current screen. */
    }
  }

  Future<void> start() => _apply((p) => p.start(_clock()));
  Future<void> completeRound() => _apply((p) => p.completeRound());
  Future<void> undoRound() => _apply((p) => p.undoRound());
  Future<void> finishStage() => _apply((p) => p.finishStage());

  /// Repeats the step whose save failed.
  Future<void> retry() async {
    final move = _lastMove;
    if (move != null) await _apply(move);
  }

  Future<void> setLiveEnabled(bool enabled) async {
    final live = _live;
    if (live == null) return;
    await live.setEnabled(enabled);
    emit(state.copyWith(liveEnabled: enabled));
    enabled ? await live.show(state.progress) : await live.clear();
  }

  Future<void> restart() async {
    if (_busy) return;
    _busy = true;
    try {
      await _data.clear();
      emit(UmrahState(loading: false, liveEnabled: state.liveEnabled));
      unawaited(_live?.show(const UmrahProgress()));
    } catch (_) {
      emit(state.copyWith(saveFailed: true));
    } finally {
      _busy = false;
    }
  }

  /// Ignores taps while a save is running so a double tap counts once.
  Future<void> _apply(UmrahProgress Function(UmrahProgress) move) async {
    if (_busy || state.loading) return;
    final next = move(state.progress);
    if (next == state.progress) return;
    _busy = true;
    _lastMove = move;
    try {
      await _data.save(next);
      emit(state.copyWith(progress: next, saveFailed: false));
      _lastMove = null;
      _mirror(next);
    } catch (_) {
      emit(state.copyWith(saveFailed: true));
    } finally {
      _busy = false;
    }
  }

  void _mirror(UmrahProgress progress) {
    final live = _live;
    if (live != null) unawaited(live.show(progress));
  }

  @override
  Future<void> close() async {
    await _external?.cancel();
    return super.close();
  }
}
