import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

Future<DateTime?> showIosDateTimePicker(
  BuildContext context, {
  DateTime? initialDateTime,
}) async {
  var temp = initialDateTime ?? DateTime.now();

  await showCupertinoModalPopup<void>(
    context: context,
    builder: (_) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Container(
        height: 350,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: Column(
          children: [
            SizedBox(
              height: 54,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Text is never coloured: cancel is the secondary label,
                  // done the label colour.
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: Text(
                      'cancel'.tr(),
                      style: context.textTheme.labelLarge?.copyWith(
                        color: context.ramadanTheme.textSecondary,
                      ),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                  CupertinoButton(
                    padding: EdgeInsets.zero,
                    child: Text(
                      'done'.tr(),
                      style: context.textTheme.labelLarge,
                    ),
                    onPressed: () {
                      Navigator.pop(context, temp);
                    },
                  ),
                ],
              ),
            ),
            // The wheel takes the Cupertino theme's picker text style.
            Expanded(
              child: CupertinoDatePicker(
                mode: CupertinoDatePickerMode.dateAndTime,
                initialDateTime: temp,
                backgroundColor: isDark
                    ? const Color(0xFF1C1C1E)
                    : Colors.white,
                itemExtent: 45,
                onDateTimeChanged: (v) => temp = v,
              ),
            ),
          ],
        ),
      );
    },
  );
  return null; // Should not reach here normally if handled by Navigator.pop
}
