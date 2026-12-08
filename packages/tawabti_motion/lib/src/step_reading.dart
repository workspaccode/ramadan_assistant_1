/// One reading of the phone's step counter: the running total of steps,
/// and when it was taken.
///
/// [at] is measured from any fixed starting point, as long as every reading
/// fed to one tracker uses the same one (Android's sensor timestamps, for
/// example). [total] only grows, except when the counter restarts, as it
/// does when the phone reboots.
class StepReading {
  const StepReading(this.at, this.total);

  final Duration at;
  final int total;

  @override
  bool operator ==(Object other) =>
      other is StepReading && other.at == at && other.total == total;

  @override
  int get hashCode => Object.hash(at, total);

  @override
  String toString() => 'StepReading(${at.inMilliseconds} ms, $total)';
}

/// Readings saved as plain text, one `milliseconds,total` per line, so a
/// real walk can be recorded once and replayed in tests.
abstract final class StepTrace {
  static String encode(Iterable<StepReading> readings) =>
      readings.map((r) => '${r.at.inMilliseconds},${r.total}').join('\n');

  /// Blank lines and lines starting with `#` are skipped, so a recording
  /// can carry notes ("# lap 3, stopped for dua").
  static List<StepReading> decode(String text) {
    final readings = <StepReading>[];
    final lines = text.split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final parts = line.split(',');
      final ms = parts.length == 2 ? int.tryParse(parts[0].trim()) : null;
      final total = parts.length == 2 ? int.tryParse(parts[1].trim()) : null;
      if (ms == null || total == null) {
        throw FormatException('Expected "milliseconds,total"', line, i + 1);
      }
      readings.add(StepReading(Duration(milliseconds: ms), total));
    }
    return readings;
  }
}
