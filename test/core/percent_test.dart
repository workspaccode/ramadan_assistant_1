import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';

void main() {
  testWidgets('Only done reads 100% and only untouched reads 0%', (
    tester,
  ) async {
    late BuildContext context;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('en'),
        delegates: const [DefaultWidgetsLocalizations.delegate],
        child: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );

    expect(context.percent(602 / 604), '99%');
    expect(context.percent(1), '100%');
    expect(context.percent(12 / 33), '36%');
    expect(context.percent(1.15), '115%');
    expect(context.percent(0), '0%');
    expect(context.percent(2 / 604), '1%');
  });
}
