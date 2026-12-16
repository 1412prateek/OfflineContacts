import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/database/app_database.dart';
import '../core/network/connectivity_service.dart';
import '../core/network/dio_client.dart';
import '../core/sync/retry_policy.dart';
import '../core/sync/sync_engine.dart';
import '../core/sync/sync_worker.dart';
import '../core/utils/clock.dart';
import '../features/contacts/data/datasources/contacts_local_datasource.dart';
import '../features/contacts/data/datasources/contacts_remote_datasource.dart';
import '../features/contacts/data/repositories/contacts_repository_impl.dart';
import '../features/contacts/domain/repositories/contacts_repository.dart';
import '../features/contacts/domain/usecases/create_contact.dart';
import '../features/contacts/domain/usecases/delete_contact.dart';
import '../features/contacts/domain/usecases/load_next_page.dart';
import '../features/contacts/domain/usecases/refresh_contacts.dart';
import '../features/contacts/domain/usecases/retry_sync.dart';
import '../features/contacts/domain/usecases/search_contacts.dart';
import '../features/contacts/domain/usecases/update_contact.dart';
import '../features/contacts/domain/usecases/watch_contact.dart';
import '../features/contacts/domain/usecases/watch_contacts.dart';
import '../features/contacts/domain/usecases/watch_sync_summary.dart';

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final dioClientProvider = Provider<DioClient>((ref) => DioClient());

final connectivityServiceProvider = Provider<ConnectivityService>(
  (ref) => ConnectivityServiceImpl(),
);

final contactsLocalDataSourceProvider = Provider<ContactsLocalDataSource>(
  (ref) => ContactsLocalDataSourceImpl(ref.watch(appDatabaseProvider)),
);

final contactsRemoteDataSourceProvider = Provider<ContactsRemoteDataSource>(
  (ref) => ContactsRemoteDataSourceImpl(ref.watch(dioClientProvider)),
);

final syncWorkerProvider = Provider<SyncWorker>(
  (ref) => SyncWorker(
    database: ref.watch(appDatabaseProvider),
    remote: ref.watch(contactsRemoteDataSourceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    clock: ref.watch(clockProvider),
    retryPolicy: const RetryPolicy(),
  ),
);

final syncEngineProvider = Provider<SyncEngine>((ref) {
  final engine = SyncEngine(
    database: ref.watch(appDatabaseProvider),
    worker: ref.watch(syncWorkerProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(engine.dispose);
  return engine;
});

final contactsRepositoryProvider = Provider<ContactsRepository>((ref) {
  final syncEngine = ref.watch(syncEngineProvider);
  return ContactsRepositoryImpl(
    local: ref.watch(contactsLocalDataSourceProvider),
    remote: ref.watch(contactsRemoteDataSourceProvider),
    connectivity: ref.watch(connectivityServiceProvider),
    clock: ref.watch(clockProvider),
    onMutationQueued: syncEngine.triggerSync,
  );
});

// Use Cases
final watchContactsUseCaseProvider = Provider<WatchContacts>(
  (ref) => WatchContacts(ref.watch(contactsRepositoryProvider)),
);

final watchContactUseCaseProvider = Provider<WatchContact>(
  (ref) => WatchContact(ref.watch(contactsRepositoryProvider)),
);

final loadNextPageUseCaseProvider = Provider<LoadNextPage>(
  (ref) => LoadNextPage(ref.watch(contactsRepositoryProvider)),
);

final refreshContactsUseCaseProvider = Provider<RefreshContacts>(
  (ref) => RefreshContacts(ref.watch(contactsRepositoryProvider)),
);

final searchContactsUseCaseProvider = Provider<SearchContacts>(
  (ref) => SearchContacts(ref.watch(contactsRepositoryProvider)),
);

final createContactUseCaseProvider = Provider<CreateContact>(
  (ref) => CreateContact(ref.watch(contactsRepositoryProvider)),
);

final updateContactUseCaseProvider = Provider<UpdateContact>(
  (ref) => UpdateContact(ref.watch(contactsRepositoryProvider)),
);

final deleteContactUseCaseProvider = Provider<DeleteContact>(
  (ref) => DeleteContact(ref.watch(contactsRepositoryProvider)),
);

final retrySyncUseCaseProvider = Provider<RetrySync>(
  (ref) => RetrySync(ref.watch(contactsRepositoryProvider)),
);

final watchSyncSummaryUseCaseProvider = Provider<WatchSyncSummary>(
  (ref) => WatchSyncSummary(ref.watch(contactsRepositoryProvider)),
);
