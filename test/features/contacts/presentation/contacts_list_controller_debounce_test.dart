import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:offline_contacts/app/providers.dart';
import 'package:offline_contacts/core/network/connectivity_service.dart';
import 'package:offline_contacts/features/contacts/domain/repositories/contacts_repository.dart';
import 'package:offline_contacts/features/contacts/presentation/providers/contacts_providers.dart';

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
    when(() => repo.hasAnyVisibleContacts()).thenAnswer((_) async => true);
    when(() => repo.getPaginationState())
        .thenAnswer((_) async => const PaginationState(hasMore: false));
    when(() => repo.searchRemote(any(), generation: any(named: 'generation')))
        .thenAnswer((_) async => const SearchRemoteResult());
  });

  test('debounces rapid search input by 350ms and only fires latest query', () {
    fakeAsync((async) {
      final container = ProviderContainer(
        overrides: [
          contactsRepositoryProvider.overrideWithValue(repo),
          connectivityServiceProvider.overrideWithValue(connectivity),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(contactsListControllerProvider.notifier);
      async.flushMicrotasks();

      controller.onSearchChanged('P');
      async.elapse(const Duration(milliseconds: 100));
      controller.onSearchChanged('Pr');
      async.elapse(const Duration(milliseconds: 100));
      controller.onSearchChanged('Pra');
      async.elapse(const Duration(milliseconds: 200));

      // Total elapsed since 'Pra' is 200ms < 350ms -> no remote search yet
      verifyNever(() => repo.searchRemote(any(), generation: any(named: 'generation')));

      async.elapse(const Duration(milliseconds: 160));
      async.flushMicrotasks();

      verify(() => repo.searchRemote('Pra', generation: any(named: 'generation')))
          .called(1);
    });
  });
}

