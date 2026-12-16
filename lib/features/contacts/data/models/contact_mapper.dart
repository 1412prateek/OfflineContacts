import 'dart:convert';

import '../../../../core/database/app_database.dart' as db;
import '../../domain/entities/contact.dart';
import '../../domain/entities/sync_queue_item.dart';

class ContactMapper {
  const ContactMapper._();

  static Contact fromDb(db.Contact row) {
    Map<String, dynamic> extras = const {};
    if (row.additionalData.isNotEmpty && row.additionalData != '{}') {
      try {
        final decoded = jsonDecode(row.additionalData);
        if (decoded is Map<String, dynamic>) {
          extras = decoded;
        }
      } catch (_) {
        extras = const {};
      }
    }

    return Contact(
      localId: row.localId,
      remoteId: row.remoteId,
      firstName: row.firstName,
      lastName: row.lastName,
      email: row.email,
      phone: row.phone,
      image: row.image,
      additionalData: extras,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      isDeleted: row.isDeleted,
      syncStatus: ContactSyncStatus.fromString(row.syncStatus),
      isLocal: row.isLocal,
      hasLocalEdits: row.hasLocalEdits,
      listVisible: row.listVisible,
    );
  }

  static SyncQueueItem queueFromDb(db.SyncQueueData row) {
    Map<String, dynamic> payload = const {};
    if (row.payload.isNotEmpty) {
      try {
        final decoded = jsonDecode(row.payload);
        if (decoded is Map<String, dynamic>) {
          payload = decoded;
        }
      } catch (_) {
        payload = const {};
      }
    }

    return SyncQueueItem(
      id: row.id,
      contactLocalId: row.contactLocalId,
      operation: SyncOperation.fromString(row.operation),
      payload: payload,
      status: SyncQueueStatus.fromString(row.status),
      retryCount: row.retryCount,
      nextRetryAt: row.nextRetryAt,
      createdAt: row.createdAt,
      lastError: row.lastError,
    );
  }
}

