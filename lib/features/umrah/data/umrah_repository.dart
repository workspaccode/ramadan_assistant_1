import '../../../core/persistence/document_store.dart';
import '../domain/umrah_models.dart';

/// Keeps a single "current" Umrah document. Every tap is written before the
/// UI moves on, so leaving or killing the app never loses the count.
class UmrahRepository implements UmrahData {
  UmrahRepository(this.store);

  final DocumentStore store;
  static const namespace = 'umrah.progress';
  static const _id = 'current';

  @override
  Future<UmrahProgress> load() async {
    final doc = await store.get(namespace, _id);
    if (doc == null || doc.isDeleted) return const UmrahProgress();
    return decode(doc.data);
  }

  @override
  Future<void> save(UmrahProgress progress) =>
      store.upsert(namespace, _id, encode(progress));

  @override
  Future<void> clear() => store.delete(namespace, _id);

  static Map<String, Object?> encode(UmrahProgress p) => {
    'stage': p.stage.name,
    'tawafRounds': p.tawafRounds,
    'saiLaps': p.saiLaps,
    'startedAt': p.startedAt?.toUtc().toIso8601String(),
  };

  /// Tolerates damaged or older payloads by clamping to a valid state.
  static UmrahProgress decode(Map<String, Object?> data) {
    final stage = UmrahStage.values.firstWhere(
      (s) => s.name == data['stage'],
      orElse: () => UmrahStage.conditions,
    );
    int count(Object? value) =>
        (value is int ? value : 0).clamp(0, UmrahProgress.rounds);
    final started = data['startedAt'];
    return UmrahProgress(
      stage: stage,
      tawafRounds: count(data['tawafRounds']),
      saiLaps: count(data['saiLaps']),
      startedAt: started is String
          ? DateTime.tryParse(started)?.toLocal()
          : null,
    );
  }
}
