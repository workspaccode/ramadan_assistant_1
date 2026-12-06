import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/models/islamic_occasion.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

/// A calm greeting for an Islamic occasion: the theme's dialog surface,
/// a crescent (or the occasion's animation), the title and one action.
class OccasionGreetingDialog extends StatelessWidget {
  final IslamicOccasion occasion;

  const OccasionGreetingDialog({super.key, required this.occasion});

  static Future<void> show(BuildContext context, IslamicOccasion occasion) {
    return showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => OccasionGreetingDialog(occasion: occasion),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asset = occasion.assetPath;
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (asset != null && asset.contains('.json'))
              Lottie.asset(asset, height: 88)
            else
              const SakinaIconChip(Icons.nightlight_round, size: 64),
            const SizedBox(height: 16),
            Text(
              occasion.titleKey.tr(),
              textAlign: TextAlign.center,
              style: context.textTheme.titleLarge?.copyWith(
                color: context.primaryColor,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              occasion.messageKey.tr(),
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.ramadanTheme.textSecondary,
                height: 1.6,
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(context),
                child: Text('close'.tr()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
