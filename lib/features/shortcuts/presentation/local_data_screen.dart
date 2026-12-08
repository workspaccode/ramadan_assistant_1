import 'package:flutter/material.dart';
import 'package:ramadan_assistant/core/extensions/context_extensions.dart';
import 'package:ramadan_assistant/core/persistence/auto_sync_service.dart';
import 'package:ramadan_assistant/core/persistence/document_store.dart';
import 'package:ramadan_assistant/core/persistence/prefs_sync_endpoint.dart';
import 'package:ramadan_assistant/features/shortcuts/presentation/sync_settings_card.dart';
import 'package:ramadan_assistant/presentation/widgets/sakina_ui.dart';

class LocalDataScreen extends StatefulWidget {
  const LocalDataScreen({
    super.key,
    required this.store,
    required this.endpoint,
    required this.sync,
  });
  final DocumentStore store;
  final PrefsSyncEndpointSource endpoint;
  final AutoSyncService sync;
  @override
  State<LocalDataScreen> createState() => _LocalDataScreenState();
}

class _LocalDataScreenState extends State<LocalDataScreen> {
  late Future<List<StoredDocument>> _pending = widget.store.pendingSync();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.loc.features_local_data)),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SakinaCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SakinaIconChip(Icons.phone_android_outlined, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.loc.features_on_device,
                        style: context.textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        context.loc.features_local_intro,
                        style: context.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SyncSettingsCard(
            endpoint: widget.endpoint,
            sync: widget.sync,
            onChanged: () =>
                setState(() => _pending = widget.store.pendingSync()),
          ),
          const SizedBox(height: 24),
          FutureBuilder<List<StoredDocument>>(
            future: _pending,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const LinearProgressIndicator();
              }
              if (snapshot.hasError) {
                return Column(
                  children: [
                    Text(context.loc.features_action_failed),
                    TextButton(
                      onPressed: () =>
                          setState(() => _pending = widget.store.pendingSync()),
                      child: Text(context.loc.retry),
                    ),
                  ],
                );
              }
              // The label leads; the count is the value beside it.
              return SakinaCard(
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.loc.features_pending_label,
                        style: context.textTheme.bodyMedium,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      context.digits(snapshot.data!.length),
                      style: context.textTheme.headlineSmall?.copyWith(
                        color: context.ramadanTheme.textPrimary,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    ),
  );
}
