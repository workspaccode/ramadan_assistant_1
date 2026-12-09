import 'package:tawabti_motion/tawabti_motion.dart';
import 'package:test/test.dart';

void main() {
  test('A recording reads back as written', () {
    const readings = [
      StepReading(Duration(milliseconds: 1000), 5000),
      StepReading(Duration(milliseconds: 1545), 5001),
      StepReading(Duration(milliseconds: 30000), 5040),
    ];
    expect(StepTrace.decode(StepTrace.encode(readings)), readings);
  });

  test('Notes and blank lines are skipped', () {
    const text = '# lap 1, from Safa\n1000,5000\n\n# dua on Marwa\n2000,5002\n';
    expect(StepTrace.decode(text), const [
      StepReading(Duration(milliseconds: 1000), 5000),
      StepReading(Duration(milliseconds: 2000), 5002),
    ]);
  });

  test('A malformed line names its line number', () {
    expect(
      () => StepTrace.decode('1000,5000\noops'),
      throwsA(isA<FormatException>().having((e) => e.offset, 'line', 2)),
    );
  });

  test('Stride grows with pace', () {
    const model = StrideModel();
    expect(model.metresPerStep(85), closeTo(0.52, 0.01));
    expect(model.metresPerStep(110), closeTo(0.68, 0.01));
    expect(model.metresPerStep(165), closeTo(1.03, 0.01));
    expect(model.metresPerStep(10), model.shortest);
    expect(model.metresPerStep(400), model.longest);
  });
}
