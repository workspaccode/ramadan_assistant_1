import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ramadan_assistant/core/l10n/app_localizations.dart';
import 'package:ramadan_assistant/features/worship/presentation/worship_strings.dart';

/// One word for a prayed prayer across the app: the worship Today tab,
/// the home tiles and prayer list, and the notification and watch action.
/// The wird keeps its own "done" word, the same as home's.
void main() {
  for (final language in ['ar', 'en', 'ur']) {
    test('$language: the prayed word is the same everywhere', () {
      final loc = lookupAppLocalizations(Locale(language));
      final worship = worshipCopy[language]!;
      expect(worship['worship_prayed'], loc.home_prayed);
      expect(loc.prayer_alert_prayed, loc.home_prayed);
      expect(worship['worship_completed'], loc.home_wird_done);
      expect(worship['worship_wird_recorded'], isNotEmpty);
    });
  }

  test('ar no longer says «أتممتها» for a prayer or the wird', () {
    final ar = worshipCopy['ar']!;
    expect(ar['worship_prayed'], 'صلّيت');
    expect(ar.values, isNot(contains('أتممتها')));
  });
}
