import 'dart:async';

import 'package:flutter/material.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/data/models/hadith_presets.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

class RotatingHadithCard extends StatefulWidget {
  const RotatingHadithCard({super.key});

  @override
  State<RotatingHadithCard> createState() => _RotatingHadithCardState();
}

class _RotatingHadithCardState extends State<RotatingHadithCard> {
  late int _currentIndex;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _currentIndex = DateTime.now().minute % HadithPresets.hadithList.length;
    _startRotation();
  }

  void _startRotation() {
    _timer = Timer.periodic(const Duration(minutes: 5), (timer) {
      if (mounted) {
        setState(() {
          _currentIndex = (_currentIndex + 1) % HadithPresets.hadithList.length;
        });
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.ramadanTheme;
    final hadith = HadithPresets.hadithList[_currentIndex];
    final lang = context.locale.languageCode;

    String content;
    switch (lang) {
      case 'ar':
        content = hadith.arabic;
        break;
      case 'ur':
        content = hadith.urdu;
        break;
      default:
        content = hadith.translation;
    }

    return SakinaCard(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.format_quote_rounded,
                color: theme.textSecondary,
                size: 28,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'daily_hadith'.tr(),
                  style: context.textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            content,
            textAlign: TextAlign.center,
            // Theme style: follows the font-size setting and carries the
            // fallback font for ﷺ.
            style: context.textTheme.bodyLarge?.copyWith(
              height: 1.8,
              fontWeight: lang == 'ar' ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            switch (hadith.source) {
              'Sahih Bukhari & Muslim' =>
                context.loc.hadith_source_bukhari_muslim,
              'Sahih Bukhari' => context.loc.hadith_source_bukhari,
              final other => other,
            },
            style: context.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
