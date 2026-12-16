import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/contact.dart';

class SyncStatusBadge extends StatelessWidget {
  const SyncStatusBadge({
    super.key,
    required this.status,
    this.compact = true,
  });

  final ContactSyncStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    if (status == ContactSyncStatus.synced && compact) {
      return const SizedBox.shrink();
    }

    final statusColors = Theme.of(context).extension<AppStatusColors>()!;
    final colorScheme = Theme.of(context).colorScheme;

    final (IconData icon, String label, Color bg, Color fg) = switch (status) {
      ContactSyncStatus.pending => (
          Icons.schedule_rounded,
          'Pending',
          statusColors.pendingContainer,
          statusColors.onPendingContainer,
        ),
      ContactSyncStatus.failed => (
          Icons.error_outline_rounded,
          'Failed',
          colorScheme.errorContainer,
          colorScheme.onErrorContainer,
        ),
      ContactSyncStatus.synced => (
          Icons.check_circle_outline_rounded,
          'Synced',
          statusColors.successContainer,
          statusColors.onSuccessContainer,
        ),
    };

    return Semantics(
      label: 'Sync status: $label',
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 4 : 6,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: compact ? 14 : 16, color: fg),
            const SizedBox(width: 4),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

