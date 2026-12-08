import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:flutter/material.dart';

class UpdateDetailsDialog extends StatelessWidget {
  final Map<String, dynamic> updateData;
  final VoidCallback? onUpdateTap;

  const UpdateDetailsDialog({
    super.key,
    required this.updateData,
    this.onUpdateTap,
  });

  @override
  Widget build(BuildContext context) {
    final lang = context.locale.languageCode;
    final title =
        updateData['title'] ?? updateData['title_$lang'] ?? 'new_update'.tr();
    final body = updateData['body'] ?? updateData['description_$lang'] ?? '';
    final version = updateData['version'] ?? '';
    final patch = updateData['patch'] ?? '';

    final features =
        updateData['features_$lang']
            ?.toString()
            .split('\n')
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];
    final fixes =
        updateData['fixes_$lang']
            ?.toString()
            .split('\n')
            .where((s) => s.isNotEmpty)
            .toList() ??
        [];

    final theme = context.ramadanTheme;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 500),
        decoration: BoxDecoration(
          // The dialog surface: white in light mode, the card grey in dark.
          color: theme.cardSurface,
          borderRadius: BorderRadius.circular(28),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header with Rocket Icon
            Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Icon(
                    Icons.rocket_launch,
                    color: theme.textSecondary,
                    size: 48,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.textTheme.titleLarge,
                  ),
                  if (version.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        // Kept left to right inside RTL text.
                        '\u2066v$version${patch.isNotEmpty ? ' (Patch #$patch)' : ''}\u2069',
                        style: context.textTheme.bodySmall,
                      ),
                    ),
                ],
              ),
            ),

            // Content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (body.isNotEmpty) ...[
                      Text(
                        body,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: theme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],

                    if (features.isNotEmpty) ...[
                      _buildSectionHeader(
                        context,
                        'new_features'.tr(),
                        Icons.star_rounded,
                      ),
                      const SizedBox(height: 12),
                      ...features.map((f) => _buildListItem(context, f)),
                      const SizedBox(height: 24),
                    ],

                    if (fixes.isNotEmpty) ...[
                      _buildSectionHeader(
                        context,
                        'bug_fixes'.tr(),
                        Icons.bug_report_rounded,
                      ),
                      const SizedBox(height: 12),
                      ...fixes.map((f) => _buildListItem(context, f)),
                    ],
                  ],
                ),
              ),
            ),

            // Footer Buttons: the theme's grey capsule for close, the tint
            // for the main action.
            Padding(
              padding: const EdgeInsets.all(24),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text('close_btn'.tr()),
                    ),
                  ),
                  if (onUpdateTap != null) ...[
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: () {
                          Navigator.pop(context);
                          onUpdateTap!();
                        },
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: Text('update_now_btn'.tr()),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
    BuildContext context,
    String title,
    IconData icon,
  ) {
    return Row(
      children: [
        Icon(icon, color: context.ramadanTheme.textSecondary, size: 20),
        const SizedBox(width: 8),
        Text(title, style: context.textTheme.titleSmall),
      ],
    );
  }

  Widget _buildListItem(BuildContext context, String text) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8, start: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(
                color: context.ramadanTheme.textSecondary,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: context.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
