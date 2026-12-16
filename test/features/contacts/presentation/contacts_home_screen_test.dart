import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:offline_contacts/app/providers.dart';
import 'package:offline_contacts/core/errors/failures.dart';
import 'package:offline_contacts/core/network/connectivity_service.dart';
import 'package:offline_contacts/core/theme/app_theme.dart';
import 'package:offline_contacts/features/contacts/domain/entities/contact.dart';
import 'package:offline_contacts/features/contacts/domain/entities/sync_queue_item.dart';
import 'package:offline_contacts/features/contacts/domain/entities/sync_summary.dart';
import 'package:offline_contacts/features/contacts/domain/repositories/contacts_repository.dart';
import 'package:offline_contacts/features/contacts/presentation/screens/contacts_home_screen.dart';

class MockContactsRepository extends Mock implements ContactsRepository {}

class MockConnectivityService extends Mock implements ConnectivityService {}

void main() {
  late MockContactsRepository repo;
  late MockConnectivityService connectivity;

  setUp(() {
    repo = MockContactsRepository();
    connectivity = MockConnectivityService();
    when(() => connectivity.isOnline).thenAnswer((_) async => true);
    when(() => connectivity.onConnectivityChanged)
        .thenAnswer((_) => const Stream.empty());
    when(() => repo.watchSyncSummary())
        .thenAnswer((_) => Stream.value(const SyncSummary()));
    when(() => repo.watchSyncQueue())
        .thenAnswer((_) => Stream.value(const <SyncQueueItem>[]));
    when(() => repo.getPaginationState())
        .thenAnswer((_) async => const PaginationState(hasMore: false));
  });

  Widget buildSubject() {
    return ProviderScope(
      overrides: [
        contactsRepositoryProvider.overrideWithValue(repo),
        connectivityServiceProvider.overrideWithValue(connectivity),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const ContactsHomeScreen(),
      ),
    );
  }

  group('ContactsHomeScreen widget tests', () {
    testWidgets('renders initial loading state', (tester) async {
      final controller = StreamController<List<Contact>>();
      when(() => repo.watchContacts()).thenAnswer((_) => controller.stream);
      when(() => repo.hasAnyVisibleContacts()).thenAnswer((_) async => false);
      when(() => repo.loadNextPage()).thenAnswer((_) async => null);

      await tester.pumpWidget(buildSubject());
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await controller.close();
    });

    testWidgets('renders loaded contacts with pending badge', (tester) async {
      final now = DateTime.utc(2026, 12, 16, 12, 0);
      final contact = Contact(
        localId: 'local-1',
        firstName: 'Ada',
        lastName: 'Lovelace',
        email: 'ada@example.com',
        phone: '+44 20 7946 0958',
        createdAt: now,
        updatedAt: now,
        syncStatus: ContactSyncStatus.pending,
        isLocal: true,
        listVisible: true,
      );

      when(() => repo.watchContacts()).thenAnswer((_) => Stream.value([contact]));
      when(() => repo.hasAnyVisibleContacts()).thenAnswer((_) async => true);
      when(() => repo.watchSyncSummary()).thenAnswer(
        (_) => Stream.value(const SyncSummary(pendingCount: 1)),
      );

      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      expect(find.text('Ada Lovelace'), findsOneWidget);
      expect(find.text('Pending'), findsOneWidget);
      expect(find.text('1 pending'), findsOneWidget);
    });

    testWidgets('renders empty state when DB has no contacts and no error', (tester) async {
      when(() => repo.watchContacts()).thenAnswer((_) => Stream.value(const []));
      when(() => repo.hasAnyVisibleContacts()).thenAnswer((_) async => false);
      when(() => repo.loadNextPage()).thenAnswer((_) async => null);

      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      expect(find.text('No contacts yet'), findsOneWidget);
      expect(find.text('Refresh'), findsOneWidget);
    });

    testWidgets('renders offline-empty error state with Retry', (tester) async {
      when(() => connectivity.isOnline).thenAnswer((_) async => false);
      when(() => repo.watchContacts()).thenAnswer((_) => Stream.value(const []));
      when(() => repo.hasAnyVisibleContacts()).thenAnswer((_) async => false);
      when(() => repo.loadNextPage())
          .thenAnswer((_) async => const OfflineFailure());

      await tester.pumpWidget(buildSubject());
      await tester.pumpAndSettle();

      expect(find.text('No cached contacts'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
    });

    testWidgets('renders long names at 2.0 text scale on 320px screen without overflow', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.utc(2026, 12, 16, 12, 0);
      final longContact = Contact(
        localId: 'long-1',
        firstName: 'Bartholomew Maximillian-Von-Schwarzenegger',
        lastName: 'Élodie 🚀 مرحبا',
        email: 'very.long.email.address.for.testing.overflow@subdomain.example.com',
        phone: '+1 (555) 123-4567',
        createdAt: now,
        updatedAt: now,
        syncStatus: ContactSyncStatus.failed,
        isLocal: true,
        listVisible: true,
      );

      when(() => repo.watchContacts())
          .thenAnswer((_) => Stream.value([longContact]));
      when(() => repo.hasAnyVisibleContacts()).thenAnswer((_) async => true);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            contactsRepositoryProvider.overrideWithValue(repo),
            connectivityServiceProvider.overrideWithValue(connectivity),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: const TextScaler.linear(2.0),
              ),
              child: child!,
            ),
            home: const ContactsHomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });
}

