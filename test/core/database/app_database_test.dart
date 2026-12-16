import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_contacts/core/database/app_database.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  group('AppDatabase schema & basics', () {
    test('creates all tables and supports contacts insert and query', () async {
      final now = DateTime.utc(2026, 12, 16, 12, 0);
      await db.into(db.contacts).insert(
            ContactsCompanion.insert(
              localId: 'local-1',
              remoteId: const Value(101),
              firstName: const Value('Ada'),
              lastName: const Value('Lovelace'),
              email: const Value('ada@example.com'),
              phone: const Value('+44 20 7946 0958'),
              createdAt: now,
              updatedAt: now,
            ),
          );

      final rows = await db.select(db.contacts).get();
      expect(rows, hasLength(1));
      expect(rows.first.localId, 'local-1');
      expect(rows.first.remoteId, 101);
      expect(rows.first.syncStatus, 'synced');
      expect(rows.first.isDeleted, isFalse);
      expect(rows.first.hasLocalEdits, isFalse);
    });

    test('allows multiple contacts with null remoteId', () async {
      final now = DateTime.utc(2026, 12, 16, 12, 0);
      await db.into(db.contacts).insert(
            ContactsCompanion.insert(
              localId: 'local-1',
              createdAt: now,
              updatedAt: now,
              isLocal: const Value(true),
            ),
          );
      await db.into(db.contacts).insert(
            ContactsCompanion.insert(
              localId: 'local-2',
              createdAt: now,
              updatedAt: now,
              isLocal: const Value(true),
            ),
          );

      final rows = await db.select(db.contacts).get();
      expect(rows, hasLength(2));
    });

    test('reads and writes sync_metadata', () async {
      expect(await db.getMetadata('next_skip'), isNull);

      await db.setMetadata('next_skip', '20');
      expect(await db.getMetadata('next_skip'), '20');

      await db.setMetadata('next_skip', '40');
      expect(await db.getMetadata('next_skip'), '40');
    });

    test('inserts and queries sync_queue with auto-increment id', () async {
      final now = DateTime.utc(2026, 12, 16, 12, 0);
      final id = await db.into(db.syncQueue).insert(
            SyncQueueCompanion.insert(
              contactLocalId: 'local-1',
              operation: 'CREATE',
              payload: '{"firstName":"Ada"}',
              createdAt: now,
            ),
          );

      expect(id, 1);
      final items = await db.select(db.syncQueue).get();
      expect(items, hasLength(1));
      expect(items.first.status, 'PENDING');
      expect(items.first.retryCount, 0);
    });
  });
}

