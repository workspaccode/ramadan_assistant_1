import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../planner/domain/planner_event.dart';
import '../planner/domain/planner_ports.dart';
import '../worship/domain/worship_data.dart';
import '../worship/domain/worship_models.dart';

/// Tasbih counted today and already saved to history.
typedef TasbihTodayReader = Future<int> Function(DateTime localDay);

/// The same total, kept up to date as sessions are saved.
typedef TasbihTodayWatch = Stream<int> Function(DateTime localDay);

class HomeDayState {
  const HomeDayState({
    this.loading = true,
    this.failed = false,
    this.saveFailed = false,
    this.worship,
    this.events = const [],
    this.tasbihSaved = 0,
  });

  final bool loading;
  final bool failed;
  final bool saveFailed;
  final WorshipSnapshot? worship;

  /// Today's appointments, earliest first.
  final List<PlannerEvent> events;
  final int tasbihSaved;

  PrayerStatus status(ObligatoryPrayer prayer) =>
      worship?.status(prayer) ?? PrayerStatus.pending;

  int get prayedCount => worship?.completedPrayers ?? 0;

  HomeDayState copyWith({
    bool? loading,
    bool? failed,
    bool? saveFailed,
    WorshipSnapshot? worship,
    List<PlannerEvent>? events,
    int? tasbihSaved,
  }) => HomeDayState(
    loading: loading ?? this.loading,
    failed: failed ?? this.failed,
    saveFailed: saveFailed ?? this.saveFailed,
    worship: worship ?? this.worship,
    events: events ?? this.events,
    tasbihSaved: tasbihSaved ?? this.tasbihSaved,
  );
}

/// Gathers today across features for the home "day line": prayer marks and
/// the wird/qada state (worship), today's appointments (planner) and saved
/// tasbih. Marking a prayer writes to the same record the worship screen uses.
class HomeDayCubit extends Cubit<HomeDayState> {
  HomeDayCubit({
    required this._worship,
    required this._planner,
    required this._tasbihToday,
    TasbihTodayWatch? tasbihWatch,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now,
       super(const HomeDayState()) {
    _plannerWatch = _planner.watch().listen(
      (all) => isClosed ? null : emit(state.copyWith(events: _today(all))),
      onError: (_) {},
    );
    // A set saved on the tasbih tab shows here without a reload; the
    // tab adds only its unsaved taps on top.
    final now = _clock();
    _tasbihWatch = tasbihWatch
        ?.call(DateTime(now.year, now.month, now.day))
        .listen(
          (saved) => isClosed ? null : emit(state.copyWith(tasbihSaved: saved)),
          onError: (_) {},
        );
  }

  final WorshipData _worship;
  final PlannerRepository _planner;
  final TasbihTodayReader _tasbihToday;
  final DateTime Function() _clock;
  StreamSubscription<List<PlannerEvent>>? _plannerWatch;
  StreamSubscription<int>? _tasbihWatch;
  bool _saving = false;

  Future<void> load() async {
    try {
      final now = _clock();
      final results = await Future.wait([
        _worship.load(day: worshipDay(now)),
        _planner.list(),
        _tasbihToday(DateTime(now.year, now.month, now.day)),
      ]);
      if (isClosed) return;
      emit(
        state.copyWith(
          loading: false,
          failed: false,
          worship: results[0] as WorshipSnapshot,
          events: _today(results[1] as List<PlannerEvent>),
          tasbihSaved: results[2] as int,
        ),
      );
    } catch (_) {
      if (!isClosed) emit(state.copyWith(loading: false, failed: true));
    }
  }

  /// «صلّيت» on/off for today. Saved first; the line only changes once the
  /// record is stored.
  Future<void> togglePrayer(ObligatoryPrayer prayer) async {
    if (_saving || state.worship == null) return;
    _saving = true;
    final next = state.status(prayer) == PrayerStatus.completed
        ? PrayerStatus.pending
        : PrayerStatus.completed;
    try {
      await _worship.recordPrayer(prayer, next, day: worshipDay(_clock()));
      final worship = await _worship.load(day: worshipDay(_clock()));
      if (!isClosed) {
        emit(state.copyWith(worship: worship, saveFailed: false));
      }
    } catch (_) {
      if (!isClosed) emit(state.copyWith(saveFailed: true));
    } finally {
      _saving = false;
    }
  }

  List<PlannerEvent> _today(List<PlannerEvent> all) {
    final now = _clock();
    final start = DateTime(now.year, now.month, now.day);
    final end = start.add(const Duration(days: 1));
    return all.where((e) {
      final at = e.startUtc.toLocal();
      return !at.isBefore(start) && at.isBefore(end);
    }).toList()..sort((a, b) => a.startUtc.compareTo(b.startUtc));
  }

  @override
  Future<void> close() async {
    await _plannerWatch?.cancel();
    await _tasbihWatch?.cancel();
    return super.close();
  }
}
