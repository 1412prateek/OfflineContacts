import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/sync_queue_item.dart';
import '../../domain/entities/sync_summary.dart';
import '../providers/contacts_providers.dart';

class SyncStatusScreen extends ConsumerWidget {
  const SyncStatusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final queueAsync = ref.watch(syncQueueStreamProvider);
    final summary =
        ref.watch(syncSummaryStreamProvider).value ?? const SyncSummary();
    final isBusy = ref.watch(syncStatusControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Status'),
        actions: [
          if (summary.hasFailed)
            TextButton.icon(
              onPressed: isBusy
                  ? null
                  : () =>
                      ref.read(syncStatusControllerProvider.notifier).retryAll(),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry all'),
            ),
        ],
      ),
      body: SafeArea(
        child: queueAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (err, _) => Center(child: Text('Failed to load queue: $err')),
          data: (items) {
            if (items.isEmpty) {
              return const _AllSyncedView();
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _SummaryCard(summary: summary);
                }
                final item = items[index - 1];
                return _QueueItemCard(
                  item: item,
                  isBusy: isBusy,
                  onRetry: () => ref
                      .read(syncStatusControllerProvider.notifier)
                      .retryItem(item.id),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.summary});
  final SyncSummary summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Wrap(
          spacing: 16,
          runSpacing: 8,
          children: [
            Text(
              'Pending: ${summary.activePendingCount}',
              style: theme.textTheme.titleSmall,
            ),
            Text(
              'Failed: ${summary.failedCount}',
              style: theme.textTheme.titleSmall?.copyWith(
                color: summary.hasFailed ? theme.colorScheme.error : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QueueItemCard extends StatelessWidget {
  const _QueueItemCard({
    required this.item,
    required this.isBusy,
    required this.onRetry,
  });

  final SyncQueueItem item;
  final bool isBusy;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = Theme.of(context).extension<AppStatusColors>()!;

    final (Color bg, Color fg) = switch (item.status) {
      SyncQueueStatus.pending => (
          statusColors.pendingContainer,
          statusColors.onPendingContainer,
        ),
      SyncQueueStatus.processing => (
          theme.colorScheme.primaryContainer,
          theme.colorScheme.onPrimaryContainer,
        ),
      SyncQueueStatus.failed => (
          theme.colorScheme.errorContainer,
          theme.colorScheme.onErrorContainer,
        ),
    };

    final displayName = [
      item.payload['firstName']?.toString(),
      item.payload['lastName']?.toString(),
    ].whereType<String>().where((s) => s.trim().isNotEmpty).join(' ');

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.operation.dbValue}${displayName.isNotEmpty ? ' · $displayName' : ''}',
                    style: theme.textTheme.titleSmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    item.status.dbValue,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Attempts: ${item.retryCount}/${AppConstants.maxSyncAttempts}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (item.lastError != null) ...[
              const SizedBox(height: 4),
              Text(
                item.lastError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (item.status == SyncQueueStatus.failed ||
                item.nextRetryAt != null) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: isBusy ? null : onRetry,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AllSyncedView extends StatelessWidget {
  const _AllSyncedView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusColors = theme.extension<AppStatusColors>()!;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.cloud_done_rounded,
              size: 64,
              color: statusColors.success,
            ),
            const SizedBox(height: 16),
            Text(
              'All changes synced',
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Your offline sync queue is empty.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

