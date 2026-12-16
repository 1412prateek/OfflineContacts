import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:offline_contacts/app/providers.dart';
import 'package:offline_contacts/core/theme/app_theme.dart';
import 'package:offline_contacts/features/contacts/domain/entities/contact.dart';
import 'package:offline_contacts/features/contacts/domain/repositories/contacts_repository.dart';
import 'package:offline_contacts/features/contacts/presentation/screens/contact_detail_screen.dart';

class MockContactsRepository extends Mock implements ContactsRepository {}

void main() {
  late MockContactsRepository repo;

  setUp(() {
    repo = MockContactsRepository();
  });

  testWidgets('ContactDetailScreen omits missing fields and has no overflow in landscape at 2.0 text scale', (tester) async {
    tester.view.physicalSize = const Size(568, 320);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final now = DateTime.utc(2026, 12, 16, 12, 0);
    final contact = Contact(
      localId: 'c1',
      firstName: 'Emily',
      lastName: 'Johnson',
      email: 'emily.johnson@x.dummyjson.com',
      phone: null, // missing phone should be omitted
      additionalData: const {
        'age': 28,
        'company': {'name': 'Dooley, Kozey and Cronin', 'title': 'Sales Manager'},
      },
      createdAt: now,
      updatedAt: now,
      syncStatus: ContactSyncStatus.synced,
    );

    when(() => repo.watchContact('c1')).thenAnswer((_) => Stream.value(contact));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactsRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
            ),
            child: child!,
          ),
          home: const ContactDetailScreen(localId: 'c1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Emily Johnson'), findsOneWidget);
    expect(find.text('Dooley, Kozey and Cronin'), findsOneWidget);
    expect(find.text('Phone'), findsNothing);
    expect(find.text('null'), findsNothing);
    expect(find.text('Call'), findsOneWidget);
    expect(find.text('Email'), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('ContactDetailScreen enables Call/Email when present and disables when missing', (tester) async {
    final now = DateTime.utc(2026, 12, 16, 12, 0);
    final contact = Contact(
      localId: 'c2',
      firstName: 'Elena',
      lastName: 'Rostova',
      email: 'elena.rostova@studio.io',
      phone: null,
      createdAt: now,
      updatedAt: now,
      syncStatus: ContactSyncStatus.synced,
    );

    when(() => repo.watchContact('c2')).thenAnswer((_) => Stream.value(contact));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          contactsRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: const ContactDetailScreen(localId: 'c2'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final callButton = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Call'), matching: find.byType(FilledButton)),
    );
    final emailButton = tester.widget<FilledButton>(
      find.ancestor(of: find.text('Email'), matching: find.byType(FilledButton)),
    );

    expect(callButton.onPressed, isNull);
    expect(emailButton.onPressed, isNotNull);
  });
}

