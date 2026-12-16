import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final statusColors = Theme.of(context).extension<AppStatusColors>()!;
    return Semantics(
      liveRegion: true,
      label: 'Offline mode. Changes are saved locally and queued to sync.',
      child: Container(
        width: double.infinity,
        color: statusColors.offlineBanner,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 16,
              color: statusColors.onOfflineBanner,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Offline — changes saved locally and will sync automatically',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: statusColors.onOfflineBanner,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

