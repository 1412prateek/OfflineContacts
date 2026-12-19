import 'dart:async';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:offline_contacts/core/database/app_database.dart' as db;
import 'package:offline_contacts/core/errors/failures.dart';
import 'package:offline_contacts/core/network/connectivity_service.dart';
import 'package:offline_contacts/core/sync/retry_policy.dart';
import 'package:offline_contacts/core/sync/sync_worker.dart';
import 'package:offline_contacts/core/utils/clock.dart';
import 'package:offline_contacts/features/contacts/data/datasources/contacts_local_datasource.dart';
import 'package:offline_contacts/features/contacts/data/datasources/contacts_remote_datasource.dart';

class MockRemoteDataSource extends Mock implements ContactsRemoteDataSource {}

class MockConnectivityService extends Mock implements ConnectivityService {}

class FakeClock implements Clock {
  FakeClock(this._now);
  DateTime _now;
  @override
  DateTime now() => _now;
  void advance(Duration d) => _now = _now.add(d);
}

void main() {
  late db.AppDatabase database;
  late ContactsLocalDataSourceImpl local;
  late MockRemoteDataSource remote;
  late MockConnectivityService connectivity;
  late FakeClock clock;
  late SyncWorker worker;

  setUp(() {
    database = db.AppDatabase(NativeDatabase.memory());
    local = ContactsLocalDataSourceImpl(database);
    remote = MockRemoteDataSource();
    connectivity = MockConnectivityService();
    clock = FakeClock(DateTime.utc(2026, 12, 16, 12, 0));
    worker = SyncWorker(
      database: database,
      remote: remote,
      connectivity: connectivity,
      clock: clock,
      retryPolicy: const RetryPolicy(maxAttempts: 5),
    );
  });

  tearDown(() async {
    await database.close();
  });

  group('SyncWorker', () {
    test('does not process while offline', () async {
      await local.createLocalContact(
        firstName: 'Offline',
        email: 'off@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      when(() => connectivity.isOnline).thenAnswer((_) async => false);

      await worker.drain();

      verifyNever(() => remote.createUser(any()));
      expect(await database.select(database.syncQueue).get(), hasLength(1));
    });

    test('CREATE success clears queue, stores remoteId, keeps isLocal=true, sets synced', () async {
      final created = await local.createLocalContact(
        firstName: 'Ada',
        email: 'ada@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.createUser(any())).thenAnswer((_) async => 209);

      await worker.drain();

      expect(await database.select(database.syncQueue).get(), isEmpty);
      final row = await (database.select(database.contacts)
            ..where((t) => t.localId.equals(created.localId)))
          .getSingle();
      expect(row.remoteId, 209);
      expect(row.isLocal, isTrue);
      expect(row.syncStatus, 'synced');
    });

    test('retryable failure persists retryCount/nextRetryAt/lastError and marks FAILED after 5 attempts', () async {
      final created = await local.createLocalContact(
        firstName: 'Retry',
        email: 'retry@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.createUser(any()))
          .thenThrow(const AppException(NetworkFailure('No internet')));

      // Attempt 1 -> retryCount=1, nextRetryAt=+2s
      await worker.drain();
      var item = (await database.select(database.syncQueue).get()).single;
      expect(item.status, 'PENDING');
      expect(item.retryCount, 1);
      expect(
        item.nextRetryAt?.toUtc(),
        clock.now().add(const Duration(seconds: 2)).toUtc(),
      );
      expect(item.lastError, 'No internet');

      // Drain before nextRetryAt does nothing
      await worker.drain();
      verify(() => remote.createUser(any())).called(1);

      // Advance through attempts 2, 3, 4, 5
      for (final expectedDelay in [2, 4, 8, 16]) {
        clock.advance(Duration(seconds: expectedDelay));
        await worker.drain();
      }

      item = (await database.select(database.syncQueue).get()).single;
      expect(item.status, 'FAILED');
      expect(item.retryCount, 5);

      final contactRow = await (database.select(database.contacts)
            ..where((t) => t.localId.equals(created.localId)))
          .getSingle();
      expect(contactRow.syncStatus, 'failed');

      // Manual retry resets counter & drains
      when(() => remote.createUser(any())).thenAnswer((_) async => 210);
      await local.retrySyncItem(item.id);
      await worker.drain();
      expect(await database.select(database.syncQueue).get(), isEmpty);
    });

    test('recovers stale PROCESSING items on startup', () async {
      final created = await local.createLocalContact(
        firstName: 'Stale',
        email: 'stale@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      await (database.update(database.syncQueue)
            ..where((t) => t.contactLocalId.equals(created.localId)))
          .write(const db.SyncQueueCompanion(status: Value('PROCESSING')));

      final recovered = await worker.recoverStaleProcessing();
      expect(recovered, 1);

      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.createUser(any())).thenAnswer((_) async => 211);
      await worker.drain();
      expect(await database.select(database.syncQueue).get(), isEmpty);
    });

    test('single-flight prevents concurrent duplicate drains', () async {
      await local.createLocalContact(
        firstName: 'Once',
        email: 'once@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      final completer = Completer<int?>();
      when(() => remote.createUser(any())).thenAnswer((_) => completer.future);

      final first = worker.drain();
      final second = worker.drain();
      await Future<void>.delayed(Duration.zero);
      completer.complete(212);
      await Future.wait([first, second]);

      verify(() => remote.createUser(any())).called(1);
    });

    test('404 rules: DELETE 404 succeeds, isLocal UPDATE 404 succeeds, remote UPDATE 404 fails', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => true);

      // 1. isLocal UPDATE 404 -> success
      await database.into(database.contacts).insert(
            db.ContactsCompanion.insert(
              localId: 'local-sim',
              remoteId: const Value(209),
              firstName: const Value('Sim'),
              isLocal: const Value(true),
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
      await local.updateLocalContact(
        localId: 'local-sim',
        firstName: 'Sim2',
        email: 'sim@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      when(() => remote.updateUser(209, any()))
          .thenThrow(const AppException(NotFoundFailure()));
      await worker.drain();
      expect(await database.select(database.syncQueue).get(), isEmpty);

      // 2. remote DELETE 404 -> success (idempotent)
      await database.into(database.contacts).insert(
            db.ContactsCompanion.insert(
              localId: 'remote-del',
              remoteId: const Value(50),
              firstName: const Value('Del'),
              isLocal: const Value(false),
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
      await local.deleteLocalContact(localId: 'remote-del', now: clock.now());
      when(() => remote.deleteUser(50))
          .thenThrow(const AppException(NotFoundFailure()));
      await worker.drain();
      expect(await database.select(database.syncQueue).get(), isEmpty);

      // 3. non-local UPDATE 404 -> FAILED immediately
      await database.into(database.contacts).insert(
            db.ContactsCompanion.insert(
              localId: 'remote-upd',
              remoteId: const Value(51),
              firstName: const Value('Upd'),
              isLocal: const Value(false),
              createdAt: clock.now(),
              updatedAt: clock.now(),
            ),
          );
      await local.updateLocalContact(
        localId: 'remote-upd',
        firstName: 'Upd2',
        email: 'upd@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      when(() => remote.updateUser(51, any()))
          .thenThrow(const AppException(NotFoundFailure()));
      await worker.drain();
      final failed = (await database.select(database.syncQueue).get()).single;
      expect(failed.status, 'FAILED');
    });

    test('maintains per-contact ordering when first op fails', () async {
      final created = await local.createLocalContact(
        firstName: 'Ordered',
        email: 'ord@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      // Mark CREATE as PROCESSING and append an UPDATE after it, then recover CREATE to PENDING
      await (database.update(database.syncQueue)
            ..where((t) => t.contactLocalId.equals(created.localId)))
          .write(const db.SyncQueueCompanion(status: Value('PROCESSING')));
      await local.updateLocalContact(
        localId: created.localId,
        firstName: 'Ordered v2',
        email: 'ord2@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      await worker.recoverStaleProcessing();

      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.createUser(any()))
          .thenThrow(const AppException(NetworkFailure()));

      await worker.drain();

      verify(() => remote.createUser(any())).called(1);
      verifyNever(() => remote.updateUser(any(), any()));
    });

    test('handles duplicate simulated remoteId 209 across multiple local CREATEs without UNIQUE error', () async {
      final first = await local.createLocalContact(
        firstName: 'First Local',
        email: 'first@example.com',
        phone: '1234567',
        now: clock.now(),
      );
      final second = await local.createLocalContact(
        firstName: 'Second Local',
        email: 'second@example.com',
        phone: '1234568',
        now: clock.now(),
      );

      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.createUser(any())).thenAnswer((_) async => 209);

      await worker.drain();

      expect(await database.select(database.syncQueue).get(), isEmpty);

      final firstRow = await (database.select(database.contacts)
            ..where((t) => t.localId.equals(first.localId)))
          .getSingle();
      final secondRow = await (database.select(database.contacts)
            ..where((t) => t.localId.equals(second.localId)))
          .getSingle();

      expect(firstRow.syncStatus, 'synced');
      expect(firstRow.remoteId, 209);
      expect(firstRow.isLocal, isTrue);

      expect(secondRow.syncStatus, 'synced');
      expect(secondRow.remoteId, isNull);
      expect(secondRow.isLocal, isTrue);
    });
  });
}

