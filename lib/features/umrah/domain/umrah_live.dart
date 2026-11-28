import 'umrah_models.dart';

/// Mirrors the current step outside the app: the lock screen and, through
/// notification bridging, a paired watch. Optional and user-switchable.
abstract interface class UmrahLiveSurface {
  Future<bool> isEnabled();
  Future<void> setEnabled(bool enabled);

  /// Shows [progress], or removes the surface when there is nothing to track.
  Future<void> show(UmrahProgress progress);
  Future<void> clear();

  /// Fires after a step was taken from outside the app (lock screen, watch),
  /// so an open screen can reload the saved progress.
  Stream<void> get externalChanges;
}

extension UmrahLiveStage on UmrahProgress {
  /// Stages worth showing on the lock screen: the pilgrim is mid-rite.
  bool get isLive => switch (stage) {
    UmrahStage.tawaf ||
    UmrahStage.afterTawaf ||
    UmrahStage.sai ||
    UmrahStage.closing => true,
    UmrahStage.conditions || UmrahStage.done => false,
  };

  /// The single forward step a lock-screen button performs in this stage.
  UmrahProgress advance() => switch (stage) {
    UmrahStage.tawaf || UmrahStage.sai => completeRound(),
    UmrahStage.afterTawaf || UmrahStage.closing => finishStage(),
    _ => this,
  };
}
