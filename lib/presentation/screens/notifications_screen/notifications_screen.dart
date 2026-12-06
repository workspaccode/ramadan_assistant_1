import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/services/preferences_service.dart';
import 'package:ramadan_assistant/presentation/screens/update_screen/update_screen.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  List<Map<String, dynamic>> _history = [];
  bool _isLoading = true;
  String _selectedCategory = 'all';

  final List<String> _categories = [
    'all',
    'instant_update',
    'manual_update',
    'maintenance',
    'greeting',
    'exclusive',
    'general',
  ];

  List<Map<String, dynamic>> get _filteredHistory {
    if (_selectedCategory == 'all') return _history;
    return _history
        .where((item) => (item['category'] ?? 'general') == _selectedCategory)
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final prefs = await PreferencesService.getInstance();
    final history = prefs.getUpdateHistory();
    setState(() {
      _history = history.reversed.toList(); // newest first
      _isLoading = false;
    });
  }

  Future<void> _clearHistory() async {
    final prefs = await PreferencesService.getInstance();
    await prefs.clearUpdateHistory();
    setState(() => _history = []);
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.ramadanTheme;

    // The same plain app bar as every other pushed screen.
    return Scaffold(
      backgroundColor: theme.background,
      appBar: AppBar(
        title: Text('notifications_title'.tr()),
        actions: [
          if (_history.isNotEmpty)
            IconButton(
              tooltip: context.loc.notifications_clear,
              onPressed: () => _showClearConfirmation(context),
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _buildCategoryFilters()),
          if (_isLoading)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_filteredHistory.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: _buildEmptyState(context),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              sliver: SliverList.separated(
                itemCount: _filteredHistory.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) =>
                    _buildNotificationCard(context, _filteredHistory[index]),
              ),
            ),
        ],
      ),
    );
  }

  /// One scrolling row of theme chips, like the library filters.
  Widget _buildCategoryFilters() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          for (final category in _categories)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: ChoiceChip(
                label: Text('category_$category'.tr()),
                selected: _selectedCategory == category,
                onSelected: (_) => setState(() => _selectedCategory = category),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SakinaIconChip(Icons.notifications_none_rounded, size: 64),
          const SizedBox(height: 16),
          Text(
            'no_notifications'.tr(),
            style: context.textTheme.titleMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'no_notifications_desc'.tr(),
            style: context.textTheme.bodySmall,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationCard(
    BuildContext context,
    Map<String, dynamic> item,
  ) {
    final theme = context.ramadanTheme;
    final type = item['type'] ?? 'general';
    final track = item['track'] ?? 'instant_update';
    final category = item['category'] ?? 'general';
    final status = item['status'] ?? 'applied';
    final title = item['title'] ?? context.loc.notifications_untitled;
    final body = item['body'] ?? '';
    final timestamp = item['timestamp'] != null
        ? DateTime.tryParse(item['timestamp'])
        : null;

    final isManual = type == 'update' && track == 'manual_update';
    final isPending = status == 'pending';

    // The category is told by its icon and label; only maintenance
    // borrows the warning colour.
    final categoryColor = category == 'maintenance'
        ? theme.warning
        : theme.primary;
    final categoryIcon = switch (category) {
      'instant_update' => Icons.bolt_rounded,
      'manual_update' => Icons.storefront_rounded,
      'maintenance' => Icons.settings_suggest_rounded,
      'greeting' => Icons.auto_awesome_rounded,
      'exclusive' => Icons.star_rounded,
      _ => Icons.notifications_active_rounded,
    };

    return SakinaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(categoryIcon, size: 16, color: categoryColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'category_$category'.tr(),
                  style: context.textTheme.labelMedium?.copyWith(
                    color: categoryColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (timestamp != null)
                Text(
                  _formatTime(context, timestamp),
                  style: context.textTheme.labelSmall,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(title, style: context.textTheme.titleMedium),
          if ('$body'.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              body,
              style: context.textTheme.bodyMedium?.copyWith(
                color: theme.textSecondary,
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (isManual && isPending) ...[
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () {
                final data = item['data'];
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => UpdateScreen(
                      updateData: data is Map
                          ? Map<String, dynamic>.from(data)
                          : null,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.system_update_rounded),
              label: Text('update_now_btn'.tr()),
            ),
          ],
        ],
      ),
    );
  }

  String _formatTime(BuildContext context, DateTime time) {
    final now = DateTime.now();
    final diff = now.difference(time);
    if (diff.inMinutes < 1) return 'now'.tr();
    // Plural forms, so Arabic reads «منذ ١٢ دقيقة» / «منذ ٥ ساعات».
    if (diff.inMinutes < 60) {
      return context.digits(
        context.loc.notifications_minutes_ago(diff.inMinutes),
      );
    }
    if (diff.inHours < 24) {
      return context.digits(context.loc.notifications_hours_ago(diff.inHours));
    }
    return context.digits(
      DateFormat.yMMMd(context.locale.languageCode).format(time),
    );
  }

  void _showClearConfirmation(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.loc.notifications_clear),
        content: Text(context.loc.notifications_clear_confirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('cancel'.tr()),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: context.errorColor,
              foregroundColor: context.colorScheme.onError,
            ),
            onPressed: () {
              _clearHistory();
              Navigator.pop(dialogContext);
            },
            child: Text(context.loc.notifications_clear),
          ),
        ],
      ),
    );
  }
}
