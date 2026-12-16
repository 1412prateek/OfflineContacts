import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:offline_contacts/app/providers.dart';
import 'package:offline_contacts/core/theme/app_theme.dart';
import 'package:offline_contacts/features/contacts/domain/entities/contact.dart';
import 'package:offline_contacts/features/contacts/domain/repositories/contacts_repository.dart';
import 'package:offline_contacts/features/contacts/presentation/screens/contact_form_screen.dart';

class MockContactsRepository extends Mock implements ContactsRepository {}

void main() {
  late MockContactsRepository repo;

  setUp(() {
    repo = MockContactsRepository();
  });

  Widget buildRouterSubject() {
    final router = GoRouter(
      initialLocation: '/contact/new',
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: Text('Home')),
        ),
        GoRoute(
          path: '/contact/new',
          builder: (context, state) => const ContactFormScreen(),
        ),
      ],
    );

    return ProviderScope(
      overrides: [
        contactsRepositoryProvider.overrideWithValue(repo),
      ],
      child: MaterialApp.router(
        theme: AppTheme.light,
        routerConfig: router,
      ),
    );
  }

  group('ContactFormScreen widget tests', () {
    testWidgets('shows inline validation errors on empty submit', (tester) async {
      await tester.pumpWidget(buildRouterSubject());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Save Contact'));
      await tester.pumpAndSettle();

      expect(find.text('First name is required'), findsOneWidget);
      expect(find.text('Email is required'), findsOneWidget);
      expect(find.text('Phone number is required'), findsOneWidget);

      verifyNever(() => repo.createContact(
            firstName: any(named: 'firstName'),
            lastName: any(named: 'lastName'),
            email: any(named: 'email'),
            phone: any(named: 'phone'),
          ));
    });

    testWidgets('disables Save while submitting and double-tap yields one create call', (tester) async {
      final completer = Completer<Contact>();
      when(() => repo.createContact(
            firstName: any(named: 'firstName'),
            lastName: any(named: 'lastName'),
            email: any(named: 'email'),
            phone: any(named: 'phone'),
          )).thenAnswer((_) => completer.future);

      await tester.pumpWidget(buildRouterSubject());
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Ada');
      await tester.enterText(fields.at(2), 'ada@example.com');
      await tester.enterText(fields.at(3), '+44 20 7946 0958');
      await tester.pump();

      final saveButton = find.byType(FilledButton);
      await tester.tap(saveButton);
      await tester.tap(saveButton);
      await tester.pump();

      // Button is disabled and shows progress indicator while in flight
      final buttonWidget = tester.widget<FilledButton>(saveButton);
      expect(buttonWidget.onPressed, isNull);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      verify(() => repo.createContact(
            firstName: 'Ada',
            lastName: '',
            email: 'ada@example.com',
            phone: '+44 20 7946 0958',
          )).called(1);

      final now = DateTime.utc(2026, 12, 16, 12, 0);
      completer.complete(Contact(
        localId: 'local-1',
        firstName: 'Ada',
        email: 'ada@example.com',
        phone: '+44 20 7946 0958',
        createdAt: now,
        updatedAt: now,
      ));
      await tester.pumpAndSettle();
    });
  });
}

