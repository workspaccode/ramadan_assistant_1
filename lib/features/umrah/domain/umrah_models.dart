/// The rites in the order they are performed. The flow only moves forward
/// through [UmrahProgress] transitions, so a restored state is always valid.
enum UmrahStage { conditions, tawaf, afterTawaf, sai, closing, done }

/// Immutable progress of one Umrah. Every transition returns a new value;
/// invalid moves return the same instance so callers can skip persistence.
class UmrahProgress {
  const UmrahProgress({
    this.stage = UmrahStage.conditions,
    this.tawafRounds = 0,
    this.saiLaps = 0,
    this.startedAt,
  });

  static const rounds = 7;

  final UmrahStage stage;
  final int tawafRounds;
  final int saiLaps;
  final DateTime? startedAt;

  /// Rounds done in the current counted stage, or null outside tawaf/sa'i.
  int? get activeCount => switch (stage) {
    UmrahStage.tawaf => tawafRounds,
    UmrahStage.sai => saiLaps,
    _ => null,
  };

  bool get isStarted => stage != UmrahStage.conditions || startedAt != null;

  UmrahProgress start(DateTime now) => stage == UmrahStage.conditions
      ? UmrahProgress(stage: UmrahStage.tawaf, startedAt: now)
      : this;

  /// Marks the current round done; the seventh round moves to the next rite.
  UmrahProgress completeRound() => switch (stage) {
    UmrahStage.tawaf when tawafRounds < rounds => _copy(
      tawafRounds: tawafRounds + 1,
      stage: tawafRounds + 1 == rounds ? UmrahStage.afterTawaf : stage,
    ),
    UmrahStage.sai when saiLaps < rounds => _copy(
      saiLaps: saiLaps + 1,
      stage: saiLaps + 1 == rounds ? UmrahStage.closing : stage,
    ),
    _ => this,
  };

  /// Reverts the last counted round, including one that finished a rite.
  UmrahProgress undoRound() => switch (stage) {
    UmrahStage.tawaf when tawafRounds > 0 => _copy(
      tawafRounds: tawafRounds - 1,
    ),
    UmrahStage.afterTawaf => _copy(
      stage: UmrahStage.tawaf,
      tawafRounds: rounds - 1,
    ),
    UmrahStage.sai when saiLaps > 0 => _copy(saiLaps: saiLaps - 1),
    UmrahStage.closing => _copy(stage: UmrahStage.sai, saiLaps: rounds - 1),
    _ => this,
  };

  /// Leaves a non-counted stage once its card is confirmed.
  UmrahProgress finishStage() => switch (stage) {
    UmrahStage.afterTawaf => _copy(stage: UmrahStage.sai),
    UmrahStage.closing => _copy(stage: UmrahStage.done),
    _ => this,
  };

  UmrahProgress _copy({UmrahStage? stage, int? tawafRounds, int? saiLaps}) =>
      UmrahProgress(
        stage: stage ?? this.stage,
        tawafRounds: tawafRounds ?? this.tawafRounds,
        saiLaps: saiLaps ?? this.saiLaps,
        startedAt: startedAt,
      );

  @override
  bool operator ==(Object other) =>
      other is UmrahProgress &&
      other.stage == stage &&
      other.tawafRounds == tawafRounds &&
      other.saiLaps == saiLaps &&
      other.startedAt?.millisecondsSinceEpoch ==
          startedAt?.millisecondsSinceEpoch;

  @override
  int get hashCode => Object.hash(
    stage,
    tawafRounds,
    saiLaps,
    startedAt?.millisecondsSinceEpoch,
  );
}

/// Storage port; the presentation layer never sees the document store.
abstract interface class UmrahData {
  Future<UmrahProgress> load();
  Future<void> save(UmrahProgress progress);
  Future<void> clear();
}
