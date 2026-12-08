import 'package:flutter/widgets.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';

/// Time until something, in words with plural forms: «ساعتان و١٥ دقيقة»,
/// «٤ ساعات و٣٦ دقيقة», never a bare «٠٤:٣٦» (no unit, and the Arabic zero
/// reads as a dot). A zero part is left out.
String timeLeftLabel(BuildContext context, Duration left) {
  if (left.isNegative) return 'passed'.tr();
  final hours = left.inHours;
  final minutes = left.inMinutes % 60;
  if (hours == 0 && minutes == 0) return 'now'.tr();
  final parts = [
    if (hours > 0) context.loc.duration_hours(hours),
    if (minutes > 0) context.loc.duration_minutes(minutes),
  ];
  return context.digits(
    parts.join(context.locale.languageCode == 'ar' ? ' و' : ' '),
  );
}
