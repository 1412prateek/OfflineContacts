import 'package:equatable/equatable.dart';

class SyncSummary extends Equatable {
  const SyncSummary({
    this.pendingCount = 0,
    this.processingCount = 0,
    this.failedCount = 0,
    this.lastSyncSuccessAt,
    this.lastSyncAttemptAt,
  });

  final int pendingCount;
  final int processingCount;
  final int failedCount;
  final DateTime? lastSyncSuccessAt;
  final DateTime? lastSyncAttemptAt;

  int get activePendingCount => pendingCount + processingCount;
  bool get hasPending => activePendingCount > 0;
  bool get hasFailed => failedCount > 0;
  bool get isAllSynced => activePendingCount == 0 && failedCount == 0;

  @override
  List<Object?> get props => [
        pendingCount,
        processingCount,
        failedCount,
        lastSyncSuccessAt,
        lastSyncAttemptAt,
      ];
}

