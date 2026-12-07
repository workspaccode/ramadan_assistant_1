import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Widget tests paint shadows unblurred (debugDisableShadows), which shows a
/// soft shadow as a hard grey band. Captures for the design report turn real
/// shadows on around toImage, and back off before the test ends, where the
/// binding checks the flag.
Future<void> showRealShadows(WidgetTester tester) => _paint(tester, real: true);

Future<void> hideRealShadows(WidgetTester tester) =>
    _paint(tester, real: false);

Future<void> _paint(WidgetTester tester, {required bool real}) async {
  debugDisableShadows = !real;
  void repaint(RenderObject object) {
    object.markNeedsPaint();
    object.visitChildren(repaint);
  }

  tester.binding.renderViews.forEach(repaint);
  await tester.pump();
}
