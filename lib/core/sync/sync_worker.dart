import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../database/app_database.dart' as db;
import '../errors/failures.dart';
import '../network/connectivity_service.dart';
import '../utils/clock.dart';
import '../../features/contacts/data/datasources/contacts_remote_datasource.dart';
import 'queue_coalescer.dart';
import 'retry_policy.dart';

class SyncWorker {
  SyncWorker({
    required db.AppDatabase database,
    required this._remote,
    required this._connectivity,
    required this._clock,
    this.retryPolicy = const RetryPolicy(),
  }) : _db = database;

  final db.AppDatabase _db;
  final ContactsRemoteDataSource _remote;
  final ConnectivityService _connectivity;
  final Clock _clock;
  final RetryPolicy retryPolicy;

  bool _isDraining = false;
  bool get isDraining => _isDraining;

  /// Resets any stale PROCESSING items left from an abrupt app termination.
  Future<int> recoverStaleProcessing() async {
    return (_db.update(_db.syncQueue)
          ..where((t) => t.status.equals('PROCESSING')))
        .write(const db.SyncQueueCompanion(status: Value('PENDING')));
  }

  /// Drains eligible PENDING ops in FIFO order, preserving per-contact ordering.
  /// Single-flight: concurrent calls return immediately while a drain is active.
  Future<void> drain() async {
    if (_isDraining) return;
    _isDraining = true;
    try {
      if (!await _connectivity.isOnline) {
        return;
      }

      final blockedContacts = <String>{};

      while (true) {
        final now = _clock.now();
        final candidates = await (_db.select(_db.syncQueue)
              ..where((t) =>
                  t.status.equals('PENDING') &
                  (t.nextRetryAt.isNull() |
                      t.nextRetryAt.isSmallerOrEqualValue(now)))
              ..orderBy([(t) => OrderingTerm.asc(t.id)]))
            .get();

        db.SyncQueueData? nextOp;
        for (final candidate in candidates) {
          if (blockedContacts.contains(candidate.contactLocalId)) {
            continue;
          }
          // Ensure no earlier op (e.g. FAILED or future-scheduled PENDING) blocks this contact.
          final earlierBlocking = await (_db.select(_db.syncQueue)
                ..where((t) =>
                    t.contactLocalId.equals(candidate.contactLocalId) &
                    t.id.isSmallerThanValue(candidate.id))
                ..limit(1))
              .get();
          if (earlierBlocking.isNotEmpty) {
            blockedContacts.add(candidate.contactLocalId);
            continue;
          }
          nextOp = candidate;
          break;
        }

        if (nextOp == null) {
          break;
        }

        if (!await _connectivity.isOnline) {
          break;
        }

        await _processItem(nextOp, blockedContacts);
      }
    } finally {
      _isDraining = false;
    }
  }

  Future<void> _processItem(
    db.SyncQueueData item,
    Set<String> blockedContacts,
  ) async {
    await (_db.update(_db.syncQueue)..where((t) => t.id.equals(item.id)))
        .write(const db.SyncQueueCompanion(status: Value('PROCESSING')));

    try {
      final payload = _decodePayload(item.payload);
      final contact = await (_db.select(_db.contacts)
            ..where((t) => t.localId.equals(item.contactLocalId)))
          .getSingleOrNull();

      int? assignedRemoteId;

      switch (item.operation) {
        case 'CREATE':
          assignedRemoteId = await _remote.createUser(payload);
        case 'UPDATE':
          final remoteId = contact?.remoteId;
          if (remoteId != null) {
            try {
              await _remote.updateUser(remoteId, payload);
            } on AppException catch (e) {
              // DummyJSON simulated IDs do not persist server-side; 404 on isLocal is expected.
              if (e.failure is NotFoundFailure && (contact?.isLocal ?? false)) {
                // Treated as acknowledged success.
              } else {
                rethrow;
              }
            }
          }
        case 'DELETE':
          final remoteId =
              contact?.remoteId ?? _parseInt(payload['remoteId']);
          if (remoteId != null) {
            try {
              await _remote.deleteUser(remoteId);
            } on AppException catch (e) {
              // 404 on DELETE is idempotent success.
              if (e.failure is! NotFoundFailure) {
                rethrow;
              }
            }
          }
      }

      await _markSuccess(item, assignedRemoteId: assignedRemoteId);
    } on AppException catch (e) {
      blockedContacts.add(item.contactLocalId);
      await _markFailure(item, e.failure);
    } catch (e) {
      blockedContacts.add(item.contactLocalId);
      await _markFailure(item, UnknownFailure(e.toString()));
    }
  }

  Future<void> _markSuccess(
    db.SyncQueueData item, {
    int? assignedRemoteId,
  }) async {
    final now = _clock.now();
    await _db.transaction(() async {
      await (_db.delete(_db.syncQueue)..where((t) => t.id.equals(item.id)))
          .go();

      if (assignedRemoteId != null) {
        final contact = await (_db.select(_db.contacts)
              ..where((t) => t.localId.equals(item.contactLocalId)))
            .getSingleOrNull();
        if (contact != null && contact.remoteId == null) {
          final existingWithRemoteId = await (_db.select(_db.contacts)
                ..where((t) =>
                    t.remoteId.equals(assignedRemoteId) &
                    t.localId.isNotValue(item.contactLocalId))
                ..limit(1))
              .getSingleOrNull();
          await (_db.update(_db.contacts)
                ..where((t) => t.localId.equals(item.contactLocalId)))
              .write(
            db.ContactsCompanion(
              // DummyJSON POST /users/add always returns simulated id 209;
              // avoid UNIQUE constraint failure if another row already holds it.
              remoteId: existingWithRemoteId == null
                  ? Value(assignedRemoteId)
                  : const Value.absent(),
              isLocal: const Value(true),
            ),
          );
        }
      }

      await QueueCoalescer.reCoalescePendingForContact(
        db: _db,
        contactLocalId: item.contactLocalId,
      );

      final remaining = await (_db.select(_db.syncQueue)
            ..where((t) => t.contactLocalId.equals(item.contactLocalId)))
          .get();

      final newStatus = remaining.isEmpty
          ? 'synced'
          : (remaining.any((r) => r.status == 'FAILED') ? 'failed' : 'pending');

      await (_db.update(_db.contacts)
            ..where((t) => t.localId.equals(item.contactLocalId)))
          .write(db.ContactsCompanion(syncStatus: Value(newStatus)));

      final nowIso = now.toUtc().toIso8601String();
      await _db.setMetadata('last_sync_success_at', nowIso);
      await _db.setMetadata('last_sync_attempt_at', nowIso);
    });
  }

  Future<void> _markFailure(db.SyncQueueData item, Failure failure) async {
    final now = _clock.now();
    final nextRetryCount = item.retryCount + 1;
    final retryable = _isRetryable(failure);
    final exceeded = retryPolicy.hasExceededMaxAttempts(nextRetryCount);

    await _db.transaction(() async {
      await _db.setMetadata(
        'last_sync_attempt_at',
        now.toUtc().toIso8601String(),
      );

      if (!retryable || exceeded) {
        await (_db.update(_db.syncQueue)..where((t) => t.id.equals(item.id)))
            .write(
          db.SyncQueueCompanion(
            status: const Value('FAILED'),
            retryCount: Value(nextRetryCount),
            nextRetryAt: const Value(null),
            lastError: Value(failure.message),
          ),
        );
        await (_db.update(_db.contacts)
              ..where((t) => t.localId.equals(item.contactLocalId)))
            .write(const db.ContactsCompanion(syncStatus: Value('failed')));
      } else {
        final delay = retryPolicy.delayForRetryCount(nextRetryCount);
        final nextRetryAt = now.add(delay);
        await (_db.update(_db.syncQueue)..where((t) => t.id.equals(item.id)))
            .write(
          db.SyncQueueCompanion(
            status: const Value('PENDING'),
            retryCount: Value(nextRetryCount),
            nextRetryAt: Value(nextRetryAt),
            lastError: Value(failure.message),
          ),
        );
        await (_db.update(_db.contacts)
              ..where((t) => t.localId.equals(item.contactLocalId)))
            .write(const db.ContactsCompanion(syncStatus: Value('pending')));
      }
    });
  }

  bool _isRetryable(Failure failure) {
    if (failure is NetworkFailure ||
        failure is TimeoutFailure ||
        failure is OfflineFailure) {
      return true;
    }
    if (failure is ServerFailure) {
      final code = failure.statusCode;
      if (code == null || code >= 500 || code == 429) {
        return true;
      }
      return false;
    }
    return false;
  }

  Map<String, dynamic> _decodePayload(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return const {};
  }

  int? _parseInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return null;
  }
}

