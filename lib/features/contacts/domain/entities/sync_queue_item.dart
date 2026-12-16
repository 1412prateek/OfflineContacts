import 'package:equatable/equatable.dart';

enum SyncOperation {
  create('CREATE'),
  update('UPDATE'),
  delete('DELETE');

  const SyncOperation(this.dbValue);
  final String dbValue;

  static SyncOperation fromString(String value) {
    switch (value.toUpperCase()) {
      case 'CREATE':
        return SyncOperation.create;
      case 'UPDATE':
        return SyncOperation.update;
      case 'DELETE':
        return SyncOperation.delete;
      default:
        return SyncOperation.update;
    }
  }
}

enum SyncQueueStatus {
  pending('PENDING'),
  processing('PROCESSING'),
  failed('FAILED');

  const SyncQueueStatus(this.dbValue);
  final String dbValue;

  static SyncQueueStatus fromString(String value) {
    switch (value.toUpperCase()) {
      case 'PROCESSING':
        return SyncQueueStatus.processing;
      case 'FAILED':
        return SyncQueueStatus.failed;
      case 'PENDING':
      default:
        return SyncQueueStatus.pending;
    }
  }
}

class SyncQueueItem extends Equatable {
  const SyncQueueItem({
    required this.id,
    required this.contactLocalId,
    required this.operation,
    required this.payload,
    required this.status,
    required this.retryCount,
    this.nextRetryAt,
    required this.createdAt,
    this.lastError,
  });

  final int id;
  final String contactLocalId;
  final SyncOperation operation;
  final Map<String, dynamic> payload;
  final SyncQueueStatus status;
  final int retryCount;
  final DateTime? nextRetryAt;
  final DateTime createdAt;
  final String? lastError;

  @override
  List<Object?> get props => [
        id,
        contactLocalId,
        operation,
        payload,
        status,
        retryCount,
        nextRetryAt,
        createdAt,
        lastError,
      ];
}

