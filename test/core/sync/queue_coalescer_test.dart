import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_contacts/core/database/app_database.dart';
import 'package:offline_contacts/core/sync/queue_coalescer.dart';
import 'package:offline_contacts/features/contacts/data/datasources/contacts_local_datasource.dart';

void main() {
  late AppDatabase db;
  late ContactsLocalDataSourceImpl local;
  final now = DateTime.utc(2026, 12, 16, 12, 0);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    local = ContactsLocalDataSourceImpl(db);
  });

  tearDown(() async {
    await db.close();
  });

  group('QueueCoalescer', () {
    test('CREATE -> Edit updates CREATE payload (still one CREATE)', () async {
      final created = await local.createLocalContact(
        firstName: 'Ada',
        email: 'ada@example.com',
        phone: '1234567',
        now: now,
      );

      await local.updateLocalContact(
        localId: created.localId,
        firstName: 'Ada Updated',
        email: 'ada2@example.com',
        phone: '7654321',
        now: now.add(const Duration(seconds: 10)),
      );

      final ops = await (db.select(db.syncQueue)
            ..where((t) => t.contactLocalId.equals(created.localId)))
          .get();
      expect(ops, hasLength(1));
      expect(ops.first.operation, 'CREATE');
      expect(ops.first.payload, contains('Ada Updated'));
    });

    test('CREATE -> Edit -> Delete hard-deletes contact and leaves empty queue', () async {
      final created = await local.createLocalContact(
        firstName: 'Ghost',
        email: 'ghost@example.com',
        phone: '1234567',
        now: now,
      );

      await local.updateLocalContact(
        localId: created.localId,
        firstName: 'Ghost 2',
        email: 'ghost2@example.com',
        phone: '1234567',
        now: now,
      );

      await local.deleteLocalContact(localId: created.localId, now: now);

      expect(await db.select(db.contacts).get(), isEmpty);
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });

    test('UPDATE -> Edit merges into one UPDATE with latest values', () async {
      await db.into(db.contacts).insert(
            ContactsCompanion.insert(
              localId: 'remote-1',
              remoteId: const Value(10),
              firstName: const Value('Bob'),
              email: const Value('bob@example.com'),
              phone: const Value('1234567'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await local.updateLocalContact(
        localId: 'remote-1',
        firstName: 'Bob v1',
        email: 'bob1@example.com',
        phone: '1234567',
        now: now,
      );
      await local.updateLocalContact(
        localId: 'remote-1',
        firstName: 'Bob v2',
        email: 'bob2@example.com',
        phone: '1234567',
        now: now,
      );

      final ops = await db.select(db.syncQueue).get();
      expect(ops, hasLength(1));
      expect(ops.first.operation, 'UPDATE');
      expect(ops.first.payload, contains('Bob v2'));
    });

    test('UPDATE -> Delete removes UPDATE, queues DELETE, sets tombstone', () async {
      await db.into(db.contacts).insert(
            ContactsCompanion.insert(
              localId: 'remote-1',
              remoteId: const Value(10),
              firstName: const Value('Bob'),
              email: const Value('bob@example.com'),
              phone: const Value('1234567'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await local.updateLocalContact(
        localId: 'remote-1',
        firstName: 'Bob v1',
        email: 'bob1@example.com',
        phone: '1234567',
        now: now,
      );
      await local.deleteLocalContact(localId: 'remote-1', now: now);

      final ops = await db.select(db.syncQueue).get();
      expect(ops, hasLength(1));
      expect(ops.first.operation, 'DELETE');

      final row = await (db.select(db.contacts)
            ..where((t) => t.localId.equals('remote-1')))
          .getSingle();
      expect(row.isDeleted, isTrue);
    });

    test('DELETE ignores subsequent edit', () async {
      await db.into(db.contacts).insert(
            ContactsCompanion.insert(
              localId: 'remote-1',
              remoteId: const Value(10),
              firstName: const Value('Bob'),
              email: const Value('bob@example.com'),
              phone: const Value('1234567'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      await local.deleteLocalContact(localId: 'remote-1', now: now);
      final updated = await local.updateLocalContact(
        localId: 'remote-1',
        firstName: 'ShouldBeIgnored',
        email: 'bob@example.com',
        phone: '1234567',
        now: now,
      );

      expect(updated, isNull);
      final ops = await db.select(db.syncQueue).get();
      expect(ops, hasLength(1));
      expect(ops.first.operation, 'DELETE');
    });

    test('PROCESSING op is not mutated; follow-up ops append and re-coalesce after finish', () async {
      final created = await local.createLocalContact(
        firstName: 'InFlight',
        email: 'inflight@example.com',
        phone: '1234567',
        now: now,
      );

      // Simulate worker marking CREATE as PROCESSING
      await (db.update(db.syncQueue)
            ..where((t) => t.contactLocalId.equals(created.localId)))
          .write(const SyncQueueCompanion(status: Value('PROCESSING')));

      // User edits twice while CREATE is PROCESSING
      await local.updateLocalContact(
        localId: created.localId,
        firstName: 'Edit 1',
        email: 'e1@example.com',
        phone: '1234567',
        now: now,
      );
      await local.updateLocalContact(
        localId: created.localId,
        firstName: 'Edit 2',
        email: 'e2@example.com',
        phone: '1234567',
        now: now,
      );

      final opsWhileProcessing = await (db.select(db.syncQueue)
            ..orderBy([(t) => OrderingTerm.asc(t.id)]))
          .get();
      expect(opsWhileProcessing, hasLength(3));
      expect(opsWhileProcessing[0].status, 'PROCESSING');
      expect(opsWhileProcessing[0].operation, 'CREATE');

      // Simulate CREATE finishing and re-coalescing trailing PENDING ops
      await (db.delete(db.syncQueue)
            ..where((t) => t.id.equals(opsWhileProcessing[0].id)))
          .go();
      await QueueCoalescer.reCoalescePendingForContact(
        db: db,
        contactLocalId: created.localId,
      );

      final coalesced = await db.select(db.syncQueue).get();
      expect(coalesced, hasLength(1));
      expect(coalesced.first.operation, 'UPDATE');
      expect(coalesced.first.payload, contains('Edit 2'));
    });
  });
}

