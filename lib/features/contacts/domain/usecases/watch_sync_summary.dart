import '../entities/sync_queue_item.dart';
import '../entities/sync_summary.dart';
import '../repositories/contacts_repository.dart';

class WatchSyncSummary {
  const WatchSyncSummary(this._repository);
  final ContactsRepository _repository;

  Stream<SyncSummary> call() => _repository.watchSyncSummary();
  Stream<List<SyncQueueItem>> watchQueue() => _repository.watchSyncQueue();
}

