import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/theme/app_theme.dart';

class SettingsDialogs {
  static void showLanguageDialog(
    BuildContext context, {
    required String currentLang,
    required Function(String) onSelected,
  }) {
    final theme = context.ramadanTheme;
    final langNames = {'ar': 'العربية', 'en': 'English', 'ur': 'اردو'};
    final langFlags = {'ar': '🇸🇦', 'en': '🇺🇸', 'ur': '🇵🇰'};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: CupertinoColors.systemBackground.resolveFrom(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey3.resolveFrom(context),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              // Title
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'language'.tr(),
                  style: context.textTheme.titleLarge,
                ),
              ),
              const Divider(height: 1),
              // Language options: the selected row is told by weight and a
              // filled check, never by colour.
              ...langNames.entries.map((entry) {
                final isSelected = currentLang == entry.key;
                return CupertinoListTile(
                  leading: Text(
                    langFlags[entry.key]!,
                    style: context.textTheme.headlineLarge,
                  ),
                  title: Text(
                    entry.value,
                    style: context.textTheme.bodyLarge?.copyWith(
                      fontWeight: isSelected ? FontWeight.w600 : null,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(
                          CupertinoIcons.checkmark_alt_circle_fill,
                          color: theme.textPrimary,
                          size: 24,
                        )
                      : null,
                  onTap: () {
                    onSelected(entry.key);
                    Navigator.pop(context);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  static void showColorPaletteDialog(
    BuildContext context, {
    required String currentPalette,
    required Function(String) onSelected,
  }) {
    final theme = context.ramadanTheme;
    final locale = context.locale;
    final isDark = context.isDark;
    // Each swatch is the palette's real tint in the current mode, so it
    // matches what the app turns into once chosen.
    Color tintOf(String id) =>
        (isDark
                ? AppTheme.getDarkTheme(locale, paletteId: id)
                : AppTheme.getLightTheme(locale, paletteId: id))
            .colorScheme
            .primary;
    final palettes = [
      {'id': 'emerald', 'name': 'Emerald Gold', 'color': tintOf('emerald')},
      {'id': 'midnight', 'name': 'Midnight Royal', 'color': tintOf('midnight')},
      {'id': 'desert', 'name': 'Desert Rose', 'color': tintOf('desert')},
      {'id': 'ocean', 'name': 'Ocean Calm', 'color': tintOf('ocean')},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: CupertinoColors.systemBackground.resolveFrom(context),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: CupertinoColors.systemGrey3.resolveFrom(context),
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
              // Title
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  'color_palette'.tr(),
                  style: context.textTheme.titleLarge,
                ),
              ),
              const Divider(height: 1),
              // Palette options: only the swatch shows the colour; the name
              // and the check stay neutral.
              ...palettes.map((palette) {
                final isSelected = currentPalette == palette['id'];
                final color = palette['color'] as Color;
                return CupertinoListTile(
                  leading: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: color.withValues(alpha: 0.3),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                  ),
                  title: Text(
                    (palette['id'] as String).tr(),
                    style: context.textTheme.bodyLarge?.copyWith(
                      fontWeight: isSelected ? FontWeight.w600 : null,
                    ),
                  ),
                  trailing: isSelected
                      ? Icon(
                          CupertinoIcons.checkmark_alt_circle_fill,
                          color: theme.textPrimary,
                          size: 24,
                        )
                      : null,
                  onTap: () {
                    onSelected(palette['id'] as String);
                    Navigator.pop(context);
                  },
                );
              }),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}
