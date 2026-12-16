import 'dart:async';

import 'package:dio/dio.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:offline_contacts/core/database/app_database.dart' as db;
import 'package:offline_contacts/core/errors/failures.dart';
import 'package:offline_contacts/core/network/connectivity_service.dart';
import 'package:offline_contacts/core/utils/clock.dart';
import 'package:offline_contacts/features/contacts/data/datasources/contacts_local_datasource.dart';
import 'package:offline_contacts/features/contacts/data/datasources/contacts_remote_datasource.dart';
import 'package:offline_contacts/features/contacts/data/models/contact_dto.dart';
import 'package:offline_contacts/features/contacts/data/repositories/contacts_repository_impl.dart';
import 'package:offline_contacts/features/contacts/domain/entities/contact.dart';
import 'package:offline_contacts/features/contacts/domain/entities/sync_queue_item.dart';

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
  late ContactsRepositoryImpl repo;

  setUpAll(() {
    registerFallbackValue(CancelToken());
  });

  setUp(() {
    database = db.AppDatabase(NativeDatabase.memory());
    local = ContactsLocalDataSourceImpl(database);
    remote = MockRemoteDataSource();
    connectivity = MockConnectivityService();
    clock = FakeClock(DateTime.utc(2026, 12, 16, 12, 0));
    repo = ContactsRepositoryImpl(
      local: local,
      remote: remote,
      connectivity: connectivity,
      clock: clock,
      pageSize: 2,
    );
  });

  tearDown(() async {
    await database.close();
  });

  ContactDto dto(int id, String first, {String? last, String? email}) =>
      ContactDto(
        id: id,
        firstName: first,
        lastName: last,
        email: email ?? '$first@example.com'.toLowerCase(),
        phone: '+1 555 010 $id',
      );

  group('Pagination & Offline Cache', () {
    test('first launch offline with empty DB returns OfflineFailure', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => false);

      final failure = await repo.loadNextPage();
      expect(failure, isA<OfflineFailure>());
      expect(await repo.hasAnyVisibleContacts(), isFalse);
      verifyNever(() => remote.fetchUsers(limit: any(named: 'limit'), skip: any(named: 'skip')));
    });

    test('loadNextPage persists to DB, deduplicates remote_id, and keeps data on page 2 failure', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.fetchUsers(limit: 2, skip: 0)).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(1, 'Alice'), dto(2, 'Bob')],
          total: 4,
          skip: 0,
          limit: 2,
        ),
      );

      final f1 = await repo.loadNextPage();
      expect(f1, isNull);

      final page1Contacts = await repo.watchContacts().first;
      expect(page1Contacts.map((c) => c.firstName), ['Alice', 'Bob']);

      // Page 2 fails
      when(() => remote.fetchUsers(limit: 2, skip: 2))
          .thenThrow(const AppException(NetworkFailure()));

      final f2 = await repo.loadNextPage();
      expect(f2, isA<NetworkFailure>());

      // Existing contacts remain in DB
      final afterFail = await repo.watchContacts().first;
      expect(afterFail, hasLength(2));

      // Retry page 2 with overlapping id=2 and new id=3
      when(() => remote.fetchUsers(limit: 2, skip: 2)).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(2, 'Bob'), dto(3, 'Charlie')],
          total: 4,
          skip: 2,
          limit: 2,
        ),
      );

      final f3 = await repo.loadNextPage();
      expect(f3, isNull);

      final afterDedup = await repo.watchContacts().first;
      expect(afterDedup.map((c) => c.remoteId), [1, 2, 3]);
    });
  });

  group('Offline CRUD & Atomic Queue', () {
    test('createContact writes contact and CREATE queue item atomically', () async {
      final created = await repo.createContact(
        firstName: '  Ada ',
        lastName: ' Lovelace ',
        email: 'ada@example.com',
        phone: '+44 20 7946 0958',
      );

      expect(created.firstName, 'Ada');
      expect(created.lastName, 'Lovelace');
      expect(created.isLocal, isTrue);
      expect(created.syncStatus, ContactSyncStatus.pending);

      final list = await repo.watchContacts().first;
      expect(list, hasLength(1));
      expect(list.first.localId, created.localId);

      final queue = await repo.watchSyncQueue().first;
      expect(queue, hasLength(1));
      expect(queue.first.operation, SyncOperation.create);
      expect(queue.first.contactLocalId, created.localId);
    });

    test('updateContact updates DB immediately and queues UPDATE', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.fetchUsers(limit: 2, skip: 0)).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(1, 'Alice', last: 'Smith')],
          total: 1,
          skip: 0,
          limit: 2,
        ),
      );
      await repo.loadNextPage();
      final alice = (await repo.watchContacts().first).single;

      final updated = await repo.updateContact(
        localId: alice.localId,
        firstName: 'Alicia',
        lastName: 'Smith',
        email: 'alicia@example.com',
        phone: '+1 555 010 999',
      );

      expect(updated?.firstName, 'Alicia');
      expect(updated?.hasLocalEdits, isTrue);
      expect(updated?.syncStatus, ContactSyncStatus.pending);

      final queue = await repo.watchSyncQueue().first;
      expect(queue, hasLength(1));
      expect(queue.first.operation, SyncOperation.update);
    });

    test('deleteContact hides row immediately and queues DELETE', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.fetchUsers(limit: 2, skip: 0)).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(1, 'Alice')],
          total: 1,
          skip: 0,
          limit: 2,
        ),
      );
      await repo.loadNextPage();
      final alice = (await repo.watchContacts().first).single;

      await repo.deleteContact(alice.localId);

      final visible = await repo.watchContacts().first;
      expect(visible, isEmpty);

      final queue = await repo.watchSyncQueue().first;
      expect(queue, hasLength(1));
      expect(queue.first.operation, SyncOperation.delete);
    });
  });

  group('Refresh Reconciliation', () {
    test('preserves local edits, never resurrects tombstones, and retains local-only contacts', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => true);
      when(() => remote.fetchUsers(limit: 2, skip: 0)).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(1, 'Alice'), dto(2, 'Bob')],
          total: 2,
          skip: 0,
          limit: 2,
        ),
      );
      await repo.loadNextPage();

      final initial = await repo.watchContacts().first;
      final alice = initial.firstWhere((c) => c.remoteId == 1);
      final bob = initial.firstWhere((c) => c.remoteId == 2);

      // Edit Alice locally, delete Bob locally, create Charlie locally
      await repo.updateContact(
        localId: alice.localId,
        firstName: 'Alice-Edited',
        lastName: null,
        email: 'alice.edited@example.com',
        phone: '+1 555 999 0000',
      );
      await repo.deleteContact(bob.localId);
      final charlie = await repo.createContact(
        firstName: 'Charlie-Local',
        email: 'charlie@example.com',
        phone: '+1 555 888 7777',
      );

      // Refresh returns old server data for id=1 and id=2
      clock.advance(const Duration(minutes: 5));
      when(() => remote.fetchUsers(limit: 2, skip: 0)).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(1, 'Alice'), dto(2, 'Bob')],
          total: 2,
          skip: 0,
          limit: 2,
        ),
      );

      final refreshFailure = await repo.refreshContacts();
      expect(refreshFailure, isNull);

      final afterRefresh = await repo.watchContacts().first;
      expect(afterRefresh.map((c) => c.localId), contains(charlie.localId));
      expect(afterRefresh.any((c) => c.remoteId == 2), isFalse);
      final refreshedAlice = afterRefresh.singleWhere((c) => c.remoteId == 1);
      expect(refreshedAlice.firstName, 'Alice-Edited');
      expect(refreshedAlice.email, 'alice.edited@example.com');
    });
  });

  group('Search & Stale Generation Guard', () {
    test('offline search matches name/email and escapes LIKE wildcards', () async {
      await repo.createContact(
        firstName: '100%Real',
        lastName: 'User_One',
        email: 'special@example.com',
        phone: '1234567',
      );
      await repo.createContact(
        firstName: 'Normal',
        lastName: 'Person',
        email: 'normal@example.com',
        phone: '7654321',
      );

      final percentMatches = await repo.watchSearchContacts('100%').first;
      expect(percentMatches, hasLength(1));
      expect(percentMatches.first.firstName, '100%Real');

      final underscoreMatches = await repo.watchSearchContacts('User_').first;
      expect(underscoreMatches, hasLength(1));

      final fullNameMatches = await repo.watchSearchContacts('Normal Person').first;
      expect(fullNameMatches, hasLength(1));
    });

    test('stale remote search response is ignored when newer generation starts', () async {
      when(() => connectivity.isOnline).thenAnswer((_) async => true);

      final slowCompleter = Completer<UsersPageDto>();
      when(() => remote.searchUsers(
            query: 'Pra',
            limit: 2,
            skip: 0,
            cancelToken: any(named: 'cancelToken'),
          )).thenAnswer((_) => slowCompleter.future);

      when(() => remote.searchUsers(
            query: 'Prateek',
            limit: 2,
            skip: 0,
            cancelToken: any(named: 'cancelToken'),
          )).thenAnswer(
        (_) async => UsersPageDto(
          users: [dto(99, 'Prateek')],
          total: 1,
          skip: 0,
          limit: 2,
        ),
      );

      final gen1Future = repo.searchRemote('Pra', generation: 1);
      final gen2Result = await repo.searchRemote('Prateek', generation: 2);
      expect(gen2Result.isStale, isFalse);

      // Now slow gen 1 completes with an unwanted user id=88
      slowCompleter.complete(
        UsersPageDto(users: [dto(88, 'Prague')], total: 1, skip: 0, limit: 2),
      );
      final gen1Result = await gen1Future;
      expect(gen1Result.isStale, isTrue);

      // id=88 must NOT be in the DB, while id=99 IS in the DB (with listVisible=false)
      final allDb = await database.select(database.contacts).get();
      expect(allDb.any((r) => r.remoteId == 88), isFalse);
      expect(allDb.any((r) => r.remoteId == 99 && r.listVisible == false), isTrue);
      // Main list should NOT show search-only row
      expect(await repo.watchContacts().first, isEmpty);
    });
  });
}

