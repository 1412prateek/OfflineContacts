import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart';

/// Transactional coalescing of offline mutations in `sync_queue`.
/// Must be called inside an active `db.transaction(...)`.
class QueueCoalescer {
  const QueueCoalescer._();

  static Future<void> enqueueCreate({
    required AppDatabase db,
    required String contactLocalId,
    required Map<String, dynamic> payload,
    required DateTime now,
  }) async {
    await db.into(db.syncQueue).insert(
          SyncQueueCompanion.insert(
            contactLocalId: contactLocalId,
            operation: 'CREATE',
            payload: jsonEncode(payload),
            status: const Value('PENDING'),
            createdAt: now,
          ),
        );
  }

  /// Coalesces an edit mutation for [contactLocalId].
  /// Returns `true` if a mutation was queued/updated, `false` if ignored (e.g. deleted).
  static Future<bool> enqueueUpdate({
    required AppDatabase db,
    required String contactLocalId,
    required Map<String, dynamic> payload,
    required DateTime now,
  }) async {
    final existingOps = await (db.select(db.syncQueue)
          ..where((t) => t.contactLocalId.equals(contactLocalId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();

    // If any DELETE is already queued (pending/processing/failed), ignore edit.
    if (existingOps.any((op) => op.operation == 'DELETE')) {
      return false;
    }

    final hasProcessing = existingOps.any((op) => op.status == 'PROCESSING');
    if (hasProcessing) {
      // Do not mutate the in-flight PROCESSING item; append a follow-up UPDATE.
      await db.into(db.syncQueue).insert(
            SyncQueueCompanion.insert(
              contactLocalId: contactLocalId,
              operation: 'UPDATE',
              payload: jsonEncode(payload),
              status: const Value('PENDING'),
              createdAt: now,
            ),
          );
      return true;
    }

    // Look for an existing CREATE or UPDATE (PENDING or FAILED).
    final createOp = existingOps.where((op) => op.operation == 'CREATE').lastOrNull;
    if (createOp != null) {
      await (db.update(db.syncQueue)..where((t) => t.id.equals(createOp.id))).write(
        SyncQueueCompanion(
          payload: Value(jsonEncode(payload)),
          status: const Value('PENDING'),
          retryCount: const Value(0),
          nextRetryAt: const Value(null),
          lastError: const Value(null),
        ),
      );
      return true;
    }

    final updateOp = existingOps.where((op) => op.operation == 'UPDATE').lastOrNull;
    if (updateOp != null) {
      await (db.update(db.syncQueue)..where((t) => t.id.equals(updateOp.id))).write(
        SyncQueueCompanion(
          payload: Value(jsonEncode(payload)),
          status: const Value('PENDING'),
          retryCount: const Value(0),
          nextRetryAt: const Value(null),
          lastError: const Value(null),
        ),
      );
      return true;
    }

    // No existing op: insert a new UPDATE.
    await db.into(db.syncQueue).insert(
          SyncQueueCompanion.insert(
            contactLocalId: contactLocalId,
            operation: 'UPDATE',
            payload: jsonEncode(payload),
            status: const Value('PENDING'),
            createdAt: now,
          ),
        );
    return true;
  }

  /// Coalesces a delete mutation for [contactLocalId].
  /// Returns `true` if the contact was hard-deleted (had an un-synced CREATE),
  /// or `false` if tombstoned with a DELETE op queued (or already deleted).
  static Future<bool> enqueueDelete({
    required AppDatabase db,
    required String contactLocalId,
    required int? remoteId,
    required DateTime now,
  }) async {
    final existingOps = await (db.select(db.syncQueue)
          ..where((t) => t.contactLocalId.equals(contactLocalId))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();

    final hasProcessing = existingOps.any((op) => op.status == 'PROCESSING');
    if (hasProcessing) {
      // Do not mutate the in-flight PROCESSING item; append a follow-up DELETE.
      if (!existingOps.any((op) => op.operation == 'DELETE')) {
        await db.into(db.syncQueue).insert(
              SyncQueueCompanion.insert(
                contactLocalId: contactLocalId,
                operation: 'DELETE',
                payload: jsonEncode({'remoteId': remoteId}),
                status: const Value('PENDING'),
                createdAt: now,
              ),
            );
      }
      return false;
    }

    final hasUnsentCreate = existingOps.any((op) => op.operation == 'CREATE');
    if (hasUnsentCreate) {
      // CREATE -> Delete: cancel CREATE and hard-delete local contact (no API call).
      await (db.delete(db.syncQueue)
            ..where((t) => t.contactLocalId.equals(contactLocalId)))
          .go();
      await (db.delete(db.contacts)
            ..where((t) => t.localId.equals(contactLocalId)))
          .go();
      return true;
    }

    // Drop any pending/failed UPDATEs for this contact.
    await (db.delete(db.syncQueue)
          ..where((t) =>
              t.contactLocalId.equals(contactLocalId) &
              t.operation.equals('UPDATE')))
        .go();

    // Avoid duplicate DELETE op if one is already queued.
    if (!existingOps.any((op) => op.operation == 'DELETE')) {
      await db.into(db.syncQueue).insert(
            SyncQueueCompanion.insert(
              contactLocalId: contactLocalId,
              operation: 'DELETE',
              payload: jsonEncode({'remoteId': remoteId}),
              status: const Value('PENDING'),
              createdAt: now,
            ),
          );
    }
    return false;
  }

  /// Re-coalesces any remaining PENDING ops for [contactLocalId] after a PROCESSING op finishes.
  static Future<void> reCoalescePendingForContact({
    required AppDatabase db,
    required String contactLocalId,
  }) async {
    final pendingOps = await (db.select(db.syncQueue)
          ..where((t) =>
              t.contactLocalId.equals(contactLocalId) &
              t.status.equals('PENDING'))
          ..orderBy([(t) => OrderingTerm.asc(t.id)]))
        .get();

    if (pendingOps.length <= 1) return;

    // If there is a DELETE, drop all preceding PENDING UPDATEs.
    final deleteOp = pendingOps.where((op) => op.operation == 'DELETE').lastOrNull;
    if (deleteOp != null) {
      for (final op in pendingOps) {
        if (op.id != deleteOp.id) {
          await (db.delete(db.syncQueue)..where((t) => t.id.equals(op.id))).go();
        }
      }
      return;
    }

    // Multiple PENDING UPDATEs -> keep only the latest payload in the earliest row.
    final updateOps = pendingOps.where((op) => op.operation == 'UPDATE').toList();
    if (updateOps.length > 1) {
      final first = updateOps.first;
      final latest = updateOps.last;
      await (db.update(db.syncQueue)..where((t) => t.id.equals(first.id))).write(
        SyncQueueCompanion(payload: Value(latest.payload)),
      );
      for (var i = 1; i < updateOps.length; i++) {
        await (db.delete(db.syncQueue)..where((t) => t.id.equals(updateOps[i].id))).go();
      }
    }
  }
}

