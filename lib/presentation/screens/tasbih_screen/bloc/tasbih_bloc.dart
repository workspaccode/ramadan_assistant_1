import 'dart:async';
import 'dart:math' as math;

import 'package:bloc/bloc.dart';
import 'package:drift/drift.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:ramadan_assistant/data/local/database/app_database.dart';
import 'package:ramadan_assistant/core/platform/home_widgets.dart';
import 'package:ramadan_assistant/features/tasbih/tasbih_live.dart';
import 'package:vibration/vibration.dart';

abstract class TasbihState extends Equatable {
  final int count;
  final int target;
  final String currentDhikr;

  const TasbihState({
    required this.count,
    required this.target,
    required this.currentDhikr,
  });

  @override
  List<Object?> get props => [count, target, currentDhikr];
}

class TasbihCounting extends TasbihState {
  const TasbihCounting({
    required super.count,
    required super.target,
    required super.currentDhikr,
  });

  TasbihCounting copyWith({int? count, int? target, String? currentDhikr}) {
    return TasbihCounting(
      count: count ?? this.count,
      target: target ?? this.target,
      currentDhikr: currentDhikr ?? this.currentDhikr,
    );
  }
}

class TasbihCompleted extends TasbihState {
  const TasbihCompleted({
    required super.count,
    required super.target,
    required super.currentDhikr,
  });
}

class TasbihSaveFailed extends TasbihState {
  final bool isCompleted;

  const TasbihSaveFailed({
    required super.count,
    required super.target,
    required super.currentDhikr,
    required this.isCompleted,
  });

  @override
  List<Object?> get props => [...super.props, isCompleted];
}

abstract class TasbihEvent extends Equatable {
  const TasbihEvent();

  @override
  List<Object?> get props => [];
}

class IncrementCounter extends TasbihEvent {}

/// Takes back the last tap.
class DecrementCounter extends TasbihEvent {}

/// Restores the count saved before the app was closed (including taps made
/// from the lock screen or watch while it was closed).
class RestoreTasbih extends TasbihEvent {}

class ResetCounter extends TasbihEvent {}

class RetryTasbihSave extends TasbihEvent {}

class ChangeDhikr extends TasbihEvent {
  final String newDhikr;
  final int target;

  const ChangeDhikr(this.newDhikr, this.target);

  @override
  List<Object?> get props => [newDhikr, target];
}

class ChangeTarget extends TasbihEvent {
  final int newTarget;

  const ChangeTarget(this.newTarget);

  @override
  List<Object?> get props => [newTarget];
}

class TasbihBloc extends Bloc<TasbihEvent, TasbihState> {
  final AppDatabase _database;
  int? _sessionRowId;
  DateTime _sessionStartedAt = DateTime.now();

  /// The count last written to [_sessionRowId]'s row.
  int _persisted = 0;

  /// Taps not yet in the history: the count minus what its row already
  /// holds. Totals add this to the saved rows, so a finished set whose
  /// target is then changed (or undone) is not counted twice.
  int get pendingCount => math.max(0, state.count - _persisted);

  TasbihSnapshot _snapshot(TasbihState s) => TasbihSnapshot(
    dhikr: s.currentDhikr,
    target: s.target,
    count: s.count,
    rowId: _sessionRowId,
    saved: _persisted,
  );

  static const List<String> defaultDhikrs = [
    'SubhanAllah',
    'Alhamdulillah',
    'Allahu Akbar',
    'La ilaha illallah',
    'Astaghfirullah',
  ];

  final TasbihCounterStore? _store;
  final TasbihLiveSurface? _live;
  StreamSubscription<TasbihLiveAction>? _liveActions;

  /// The lock-screen / watch surface, when the app provides one.
  TasbihLiveSurface? get live => _live;

  TasbihBloc(
    this._database, {
    TasbihCounterStore? counterStore,
    TasbihLiveSurface? live,
  }) : _store = counterStore,
       _live = live,
       super(
         const TasbihCounting(
           count: 0,
           target: 33,
           currentDhikr: 'SubhanAllah',
         ),
       ) {
    // Pick up counts the home-screen widget stored first, so a press on
    // the lock screen never overwrites them.
    _liveActions = live?.actions.listen((action) {
      add(RestoreTasbih());
      add(
        action == TasbihLiveAction.increment
            ? IncrementCounter()
            : DecrementCounter(),
      );
    });
    // Serialize actions so fast taps cannot create duplicate saved sessions.
    on<TasbihEvent>((event, emit) async {
      switch (event) {
        case IncrementCounter():
          await _onIncrementCounter(event, emit);
        case DecrementCounter():
          _onDecrementCounter(emit);
        case RestoreTasbih():
          await _onRestore(emit);
        case ResetCounter():
          await _onResetCounter(event, emit);
        case ChangeDhikr():
          await _onChangeDhikr(event, emit);
        case ChangeTarget():
          _onChangeTarget(event, emit);
        case RetryTasbihSave():
          if (await _trySaveSession(emit)) {
            emit(
              state.count >= state.target
                  ? TasbihCompleted(
                      count: state.count,
                      target: state.target,
                      currentDhikr: state.currentDhikr,
                    )
                  : TasbihCounting(
                      count: state.count,
                      target: state.target,
                      currentDhikr: state.currentDhikr,
                    ),
            );
          }
      }
    }, transformer: (events, mapper) => events.asyncExpand(mapper));
  }

  Future<void> _saveSession() async {
    if (state.count > 0) {
      final entry = TasbihSessionsCompanion.insert(
        dhikrName: state.currentDhikr,
        count: state.count,
        targetCount: state.target,
        createdAt: _sessionStartedAt,
        completedAt: Value(state.count >= state.target ? DateTime.now() : null),
      );
      final rowId = _sessionRowId;
      // An update keeps the row's start time (lost on a relaunch); a row
      // deleted meanwhile (history cleared) is written again.
      final updated = rowId == null
          ? 0
          : await (_database.update(_database.tasbihSessions)
                  ..where((row) => row.id.equals(rowId)))
                .write(entry.copyWith(createdAt: const Value.absent()));
      if (updated == 0) {
        _sessionRowId = await _database
            .into(_database.tasbihSessions)
            .insert(entry);
      }
      _persisted = state.count;
      // The row id must survive a relaunch, or the same set is saved again.
      unawaited(_store?.save(_snapshot(state)).catchError((_) {}));
    }
  }

  Future<bool> _trySaveSession(Emitter<TasbihState> emit) async {
    try {
      await _saveSession();
      return true;
    } catch (error, stackTrace) {
      debugPrint('Tasbih session save failed: $error\n$stackTrace');
      emit(
        TasbihSaveFailed(
          count: state.count,
          target: state.target,
          currentDhikr: state.currentDhikr,
          isCompleted: state.count >= state.target,
        ),
      );
      return false;
    }
  }

  Future<void> _onIncrementCounter(
    IncrementCounter event,
    Emitter<TasbihState> emit,
  ) async {
    final currentState = state;
    final newCount = currentState.count + 1;

    // Haptic feedback
    unawaited(_vibrate(newCount, currentState.target));

    if (newCount >= currentState.target) {
      emit(
        TasbihCompleted(
          count: newCount,
          target: currentState.target,
          currentDhikr: currentState.currentDhikr,
        ),
      );
      await _trySaveSession(emit);
    } else {
      if (currentState is TasbihSaveFailed) {
        emit(
          TasbihSaveFailed(
            count: newCount,
            target: currentState.target,
            currentDhikr: currentState.currentDhikr,
            isCompleted: false,
          ),
        );
      } else if (currentState is TasbihCounting) {
        emit(currentState.copyWith(count: newCount));
      } else {
        emit(
          TasbihCounting(
            count: newCount,
            target: currentState.target,
            currentDhikr: currentState.currentDhikr,
          ),
        );
      }
    }
  }

  void _onDecrementCounter(Emitter<TasbihState> emit) {
    if (state.count <= 0) return;
    final count = state.count - 1;
    emit(
      state is TasbihSaveFailed
          ? TasbihSaveFailed(
              count: count,
              target: state.target,
              currentDhikr: state.currentDhikr,
              isCompleted: count >= state.target,
            )
          : TasbihCounting(
              count: count,
              target: state.target,
              currentDhikr: state.currentDhikr,
            ),
    );
  }

  Future<void> _onRestore(Emitter<TasbihState> emit) async {
    final store = _store;
    if (store == null) return;
    try {
      final saved = await store.load();
      if (saved == null || saved.count == 0 && state.count > 0) return;
      // After a relaunch, pick up the row this set was saved in.
      if (_sessionRowId == null && saved.rowId != null) {
        _sessionRowId = saved.rowId;
        _persisted = saved.saved;
      }
      final completed = saved.count >= saved.target;
      emit(
        completed
            ? TasbihCompleted(
                count: saved.count,
                target: saved.target,
                currentDhikr: saved.dhikr,
              )
            : TasbihCounting(
                count: saved.count,
                target: saved.target,
                currentDhikr: saved.dhikr,
              ),
      );
      // A set finished from the lock screen still belongs in the history;
      // one already saved is written again only if it has grown since.
      if (completed && saved.count > _persisted) await _trySaveSession(emit);
    } catch (error) {
      debugPrint('Tasbih restore failed: $error');
    }
  }

  /// Every new count is kept for the next launch and mirrored on the lock
  /// screen / watch when that surface is switched on.
  @override
  void onChange(Change<TasbihState> change) {
    super.onChange(change);
    final snapshot = _snapshot(change.nextState);
    final store = _store, live = _live;
    if (store != null) {
      unawaited(
        store
            .save(snapshot)
            .then((_) => HomeWidgets.refresh())
            .catchError((_) {}),
      );
    }
    if (live != null) unawaited(live.show(snapshot));
  }

  /// Switches the lock-screen / watch counter on or off.
  Future<void> setLiveEnabled(bool enabled) async {
    final live = _live;
    if (live == null) return;
    await live.setEnabled(enabled);
    if (enabled) {
      await live.show(_snapshot(state));
    } else {
      await live.clear();
    }
  }

  @override
  Future<void> close() async {
    await _liveActions?.cancel();
    return super.close();
  }

  Future<void> _vibrate(int count, int target) async {
    try {
      if (count % 33 == 0 || count == target) {
        await Vibration.vibrate(pattern: [0, 100, 50, 100]);
      } else {
        await Vibration.vibrate(duration: 50);
      }
    } on PlatformException catch (error) {
      debugPrint('Tasbih haptic feedback unavailable: $error');
    } on MissingPluginException catch (error) {
      debugPrint('Tasbih haptic feedback unavailable: $error');
    }
  }

  Future<void> _onResetCounter(
    ResetCounter event,
    Emitter<TasbihState> emit,
  ) async {
    if (!await _trySaveSession(emit)) return;
    _sessionRowId = null;
    _persisted = 0;
    _sessionStartedAt = DateTime.now();
    emit(
      TasbihCounting(
        count: 0,
        target: state.target,
        currentDhikr: state.currentDhikr,
      ),
    );
  }

  Future<void> _onChangeDhikr(
    ChangeDhikr event,
    Emitter<TasbihState> emit,
  ) async {
    if (event.target <= 0) return;
    if (!await _trySaveSession(emit)) return;
    _sessionRowId = null;
    _persisted = 0;
    _sessionStartedAt = DateTime.now();
    emit(
      TasbihCounting(
        count: 0,
        target: event.target,
        currentDhikr: event.newDhikr,
      ),
    );
  }

  void _onChangeTarget(ChangeTarget event, Emitter<TasbihState> emit) {
    if (event.newTarget <= 0) return;
    if (state is TasbihSaveFailed) {
      emit(
        TasbihSaveFailed(
          count: state.count,
          target: event.newTarget,
          currentDhikr: state.currentDhikr,
          isCompleted: state.count >= event.newTarget,
        ),
      );
      return;
    }
    emit(
      TasbihCounting(
        count: state.count,
        target: event.newTarget,
        currentDhikr: state.currentDhikr,
      ),
    );
  }
}
