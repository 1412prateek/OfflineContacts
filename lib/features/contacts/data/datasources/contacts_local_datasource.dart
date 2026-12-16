import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/database/app_database.dart' as db;
import '../../../../core/sync/queue_coalescer.dart';
import '../../domain/entities/contact.dart';
import '../../domain/entities/sync_queue_item.dart';
import '../../domain/entities/sync_summary.dart';
import '../models/contact_dto.dart';
import '../models/contact_mapper.dart';

abstract class ContactsLocalDataSource {
  Stream<List<Contact>> watchVisibleContacts();
  Stream<Contact?> watchContact(String localId);
  Stream<List<Contact>> watchSearchContacts(String query);
  Stream<SyncSummary> watchSyncSummary();
  Stream<List<SyncQueueItem>> watchSyncQueue();

  Future<bool> hasAnyVisibleContacts();
  Future<String?> getMetadata(String key);
  Future<void> setMetadata(String key, String value);

  Future<void> upsertRemoteUsers(
    List<ContactDto> dtos, {
    required bool fromMainList,
    required DateTime now,
    int? nextSkip,
    int? total,
    DateTime? lastRefreshAt,
  });

  Future<Contact> createLocalContact({
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
    required DateTime now,
  });

  Future<Contact?> updateLocalContact({
    required String localId,
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
    required DateTime now,
  });

  Future<void> deleteLocalContact({
    required String localId,
    required DateTime now,
  });

  Future<void> retrySyncItem(int queueId);
  Future<void> retryAllFailed();
}

class ContactsLocalDataSourceImpl implements ContactsLocalDataSource {
  ContactsLocalDataSourceImpl(this._db, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  final db.AppDatabase _db;
  final Uuid _uuid;

  @override
  Stream<List<Contact>> watchVisibleContacts() {
    final query = _db.select(_db.contacts)
      ..where(
        (t) =>
            t.isDeleted.equals(false) &
            (t.listVisible.equals(true) | t.isLocal.equals(true)),
      );
    return query.watch().map((rows) {
      final list = rows.map(ContactMapper.fromDb).toList();
      list.sort((a, b) {
        if (a.isLocal != b.isLocal) {
          return a.isLocal ? -1 : 1;
        }
        if (a.isLocal && b.isLocal) {
          return b.createdAt.compareTo(a.createdAt);
        }
        final aId = a.remoteId ?? 1 << 30;
        final bId = b.remoteId ?? 1 << 30;
        return aId.compareTo(bId);
      });
      return list;
    });
  }

  @override
  Stream<Contact?> watchContact(String localId) {
    final query = _db.select(_db.contacts)
      ..where((t) => t.localId.equals(localId) & t.isDeleted.equals(false));
    return query.watchSingleOrNull().map(
          (row) => row == null ? null : ContactMapper.fromDb(row),
        );
  }

  @override
  Stream<List<Contact>> watchSearchContacts(String query) {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return Stream.value(const []);
    }
    final escaped = trimmed
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    final pattern = '%$escaped%';

    final selectQuery = _db.customSelect(
      '''
      SELECT * FROM contacts
      WHERE is_deleted = 0
        AND (
          LOWER(COALESCE(first_name, '')) LIKE LOWER(?) ESCAPE '\\'
          OR LOWER(COALESCE(last_name, '')) LIKE LOWER(?) ESCAPE '\\'
          OR LOWER(TRIM(COALESCE(first_name, '') || ' ' || COALESCE(last_name, ''))) LIKE LOWER(?) ESCAPE '\\'
          OR LOWER(COALESCE(email, '')) LIKE LOWER(?) ESCAPE '\\'
        )
      ORDER BY is_local DESC, created_at DESC, remote_id ASC
      ''',
      variables: [
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
      ],
      readsFrom: {_db.contacts},
    );

    return selectQuery.watch().map((rows) {
      return rows.map((row) {
        final mapped = _db.contacts.map(row.data);
        return ContactMapper.fromDb(mapped);
      }).toList();
    });
  }

  @override
  Stream<SyncSummary> watchSyncSummary() {
    return _db.select(_db.syncQueue).watch().asyncMap((rows) async {
      var pending = 0;
      var processing = 0;
      var failed = 0;
      for (final row in rows) {
        switch (row.status) {
          case 'PENDING':
            pending++;
          case 'PROCESSING':
            processing++;
          case 'FAILED':
            failed++;
        }
      }
      final lastSuccessStr = await _db.getMetadata('last_sync_success_at');
      final lastAttemptStr = await _db.getMetadata('last_sync_attempt_at');
      return SyncSummary(
        pendingCount: pending,
        processingCount: processing,
        failedCount: failed,
        lastSyncSuccessAt:
            lastSuccessStr != null ? DateTime.tryParse(lastSuccessStr) : null,
        lastSyncAttemptAt:
            lastAttemptStr != null ? DateTime.tryParse(lastAttemptStr) : null,
      );
    });
  }

  @override
  Stream<List<SyncQueueItem>> watchSyncQueue() {
    final query = _db.select(_db.syncQueue)
      ..orderBy([(t) => OrderingTerm.asc(t.id)]);
    return query.watch().map(
          (rows) => rows.map(ContactMapper.queueFromDb).toList(),
        );
  }

  @override
  Future<bool> hasAnyVisibleContacts() async {
    final row = await (_db.select(_db.contacts)
          ..where(
            (t) =>
                t.isDeleted.equals(false) &
                (t.listVisible.equals(true) | t.isLocal.equals(true)),
          )
          ..limit(1))
        .getSingleOrNull();
    return row != null;
  }

  @override
  Future<String?> getMetadata(String key) => _db.getMetadata(key);

  @override
  Future<void> setMetadata(String key, String value) =>
      _db.setMetadata(key, value);

  @override
  Future<void> upsertRemoteUsers(
    List<ContactDto> dtos, {
    required bool fromMainList,
    required DateTime now,
    int? nextSkip,
    int? total,
    DateTime? lastRefreshAt,
  }) async {
    await _db.transaction(() async {
      for (final dto in dtos) {
        final existing = await (_db.select(_db.contacts)
              ..where((t) => t.remoteId.equals(dto.id)))
            .getSingleOrNull();

        final encodedExtras = jsonEncode(dto.additionalData);

        if (existing == null) {
          await _db.into(_db.contacts).insert(
                db.ContactsCompanion.insert(
                  localId: _uuid.v4(),
                  remoteId: Value(dto.id),
                  firstName: Value(dto.firstName),
                  lastName: Value(dto.lastName),
                  email: Value(dto.email),
                  phone: Value(dto.phone),
                  image: Value(dto.image),
                  additionalData: Value(encodedExtras),
                  createdAt: now,
                  updatedAt: now,
                  isDeleted: const Value(false),
                  syncStatus: const Value('synced'),
                  isLocal: const Value(false),
                  hasLocalEdits: const Value(false),
                  listVisible: Value(fromMainList),
                ),
              );
          continue;
        }

        // Tombstones are permanent: refresh never resurrects deleted rows.
        if (existing.isDeleted) {
          continue;
        }

        final queuedOps = await (_db.select(_db.syncQueue)
              ..where((t) => t.contactLocalId.equals(existing.localId))
              ..limit(1))
            .get();
        final protectLocalFields = existing.hasLocalEdits || queuedOps.isNotEmpty;
        final keepVisible = existing.listVisible || fromMainList;

        if (protectLocalFields) {
          // Keep local user-editable fields; update non-user metadata & listVisible only.
          await (_db.update(_db.contacts)
                ..where((t) => t.localId.equals(existing.localId)))
              .write(
            db.ContactsCompanion(
              additionalData: Value(encodedExtras),
              listVisible: Value(keepVisible),
            ),
          );
        } else {
          await (_db.update(_db.contacts)
                ..where((t) => t.localId.equals(existing.localId)))
              .write(
            db.ContactsCompanion(
              firstName: Value(dto.firstName),
              lastName: Value(dto.lastName),
              email: Value(dto.email),
              phone: Value(dto.phone),
              image: Value(dto.image),
              additionalData: Value(encodedExtras),
              updatedAt: Value(now),
              listVisible: Value(keepVisible),
            ),
          );
        }
      }

      if (nextSkip != null) {
        await _db.setMetadata('next_skip', nextSkip.toString());
      }
      if (total != null) {
        await _db.setMetadata('total', total.toString());
      }
      if (lastRefreshAt != null) {
        await _db.setMetadata(
          'last_refresh_at',
          lastRefreshAt.toUtc().toIso8601String(),
        );
      }
    });
  }

  @override
  Future<Contact> createLocalContact({
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
    required DateTime now,
  }) async {
    final localId = _uuid.v4();
    final trimmedFirst = firstName.trim();
    final trimmedLast = lastName?.trim();
    final cleanLast =
        (trimmedLast == null || trimmedLast.isEmpty) ? null : trimmedLast;
    final trimmedEmail = email.trim();
    final trimmedPhone = phone.trim();

    final payload = <String, dynamic>{
      'firstName': trimmedFirst,
      'lastName': ?cleanLast,
      'email': trimmedEmail,
      'phone': trimmedPhone,
    };

    return _db.transaction(() async {
      await _db.into(_db.contacts).insert(
            db.ContactsCompanion.insert(
              localId: localId,
              firstName: Value(trimmedFirst),
              lastName: Value(cleanLast),
              email: Value(trimmedEmail),
              phone: Value(trimmedPhone),
              createdAt: now,
              updatedAt: now,
              isDeleted: const Value(false),
              syncStatus: const Value('pending'),
              isLocal: const Value(true),
              hasLocalEdits: const Value(true),
              listVisible: const Value(true),
            ),
          );

      await QueueCoalescer.enqueueCreate(
        db: _db,
        contactLocalId: localId,
        payload: payload,
        now: now,
      );

      final row = await (_db.select(_db.contacts)
            ..where((t) => t.localId.equals(localId)))
          .getSingle();
      return ContactMapper.fromDb(row);
    });
  }

  @override
  Future<Contact?> updateLocalContact({
    required String localId,
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
    required DateTime now,
  }) async {
    final trimmedFirst = firstName.trim();
    final trimmedLast = lastName?.trim();
    final cleanLast =
        (trimmedLast == null || trimmedLast.isEmpty) ? null : trimmedLast;
    final trimmedEmail = email.trim();
    final trimmedPhone = phone.trim();

    final payload = <String, dynamic>{
      'firstName': trimmedFirst,
      'lastName': cleanLast ?? '',
      'email': trimmedEmail,
      'phone': trimmedPhone,
    };

    return _db.transaction(() async {
      final existing = await (_db.select(_db.contacts)
            ..where((t) => t.localId.equals(localId)))
          .getSingleOrNull();
      if (existing == null || existing.isDeleted) {
        return null;
      }

      final queued = await QueueCoalescer.enqueueUpdate(
        db: _db,
        contactLocalId: localId,
        payload: payload,
        now: now,
      );
      if (!queued) {
        return null;
      }

      await (_db.update(_db.contacts)..where((t) => t.localId.equals(localId)))
          .write(
        db.ContactsCompanion(
          firstName: Value(trimmedFirst),
          lastName: Value(cleanLast),
          email: Value(trimmedEmail),
          phone: Value(trimmedPhone),
          updatedAt: Value(now),
          syncStatus: const Value('pending'),
          hasLocalEdits: const Value(true),
        ),
      );

      final updated = await (_db.select(_db.contacts)
            ..where((t) => t.localId.equals(localId)))
          .getSingle();
      return ContactMapper.fromDb(updated);
    });
  }

  @override
  Future<void> deleteLocalContact({
    required String localId,
    required DateTime now,
  }) async {
    await _db.transaction(() async {
      final existing = await (_db.select(_db.contacts)
            ..where((t) => t.localId.equals(localId)))
          .getSingleOrNull();
      if (existing == null || existing.isDeleted) {
        return;
      }

      final hardDeleted = await QueueCoalescer.enqueueDelete(
        db: _db,
        contactLocalId: localId,
        remoteId: existing.remoteId,
        now: now,
      );

      if (!hardDeleted) {
        await (_db.update(_db.contacts)
              ..where((t) => t.localId.equals(localId)))
            .write(
          db.ContactsCompanion(
            isDeleted: const Value(true),
            updatedAt: Value(now),
            syncStatus: const Value('pending'),
          ),
        );
      }
    });
  }

  @override
  Future<void> retrySyncItem(int queueId) async {
    await _db.transaction(() async {
      final item = await (_db.select(_db.syncQueue)
            ..where((t) => t.id.equals(queueId)))
          .getSingleOrNull();
      if (item == null) return;

      await (_db.update(_db.syncQueue)..where((t) => t.id.equals(queueId)))
          .write(
        const db.SyncQueueCompanion(
          status: Value('PENDING'),
          retryCount: Value(0),
          nextRetryAt: Value(null),
          lastError: Value(null),
        ),
      );

      await (_db.update(_db.contacts)
            ..where((t) => t.localId.equals(item.contactLocalId)))
          .write(const db.ContactsCompanion(syncStatus: Value('pending')));
    });
  }

  @override
  Future<void> retryAllFailed() async {
    await _db.transaction(() async {
      final failedItems = await (_db.select(_db.syncQueue)
            ..where((t) => t.status.equals('FAILED')))
          .get();
      if (failedItems.isEmpty) return;

      await (_db.update(_db.syncQueue)
            ..where((t) => t.status.equals('FAILED')))
          .write(
        const db.SyncQueueCompanion(
          status: Value('PENDING'),
          retryCount: Value(0),
          nextRetryAt: Value(null),
          lastError: Value(null),
        ),
      );

      final contactIds = failedItems.map((e) => e.contactLocalId).toSet();
      for (final localId in contactIds) {
        await (_db.update(_db.contacts)
              ..where((t) => t.localId.equals(localId)))
            .write(const db.ContactsCompanion(syncStatus: Value('pending')));
      }
    });
  }
}

