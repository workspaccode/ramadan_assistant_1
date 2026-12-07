import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

void main() {
  Future<List<String?>> pump(
    WidgetTester tester, {
    required String? selected,
    bool enabled = true,
  }) async {
    final changes = <String?>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.getLightTheme(const Locale('en')),
        home: Scaffold(
          body: Center(
            child: SakinaSegmentedControl<String>(
              segments: const [('a', 'Prayed'), ('b', 'Missed')],
              selected: selected,
              onChanged: enabled ? changes.add : null,
            ),
          ),
        ),
      ),
    );
    return changes;
  }

  testWidgets('tapping a segment chooses it', (tester) async {
    final changes = await pump(tester, selected: null);
    await tester.tap(find.text('Missed'));
    expect(changes, ['b']);
  });

  testWidgets('tapping the chosen segment clears it', (tester) async {
    final changes = await pump(tester, selected: 'a');
    await tester.tap(find.text('Prayed'));
    expect(changes, [null]);
  });

  testWidgets('a disabled control ignores taps', (tester) async {
    final changes = await pump(tester, selected: 'a', enabled: false);
    await tester.tap(find.text('Missed'));
    expect(changes, isEmpty);
  });

  testWidgets('segments are equal, 48 tall, and announce selection', (
    tester,
  ) async {
    await pump(tester, selected: 'a');
    final a = tester.getSize(
      find.ancestor(of: find.text('Prayed'), matching: find.byType(Expanded)),
    );
    final b = tester.getSize(
      find.ancestor(of: find.text('Missed'), matching: find.byType(Expanded)),
    );
    expect(a.width, b.width);
    expect(
      tester.getSize(find.byType(SakinaSegmentedControl<String>)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSemantics(find.text('Prayed')),
      isSemantics(
        isButton: true,
        isSelected: true,
        isInMutuallyExclusiveGroup: true,
      ),
    );
    expect(
      tester.getSemantics(find.text('Missed')),
      isSemantics(isButton: true, isSelected: false),
    );
  });
}
