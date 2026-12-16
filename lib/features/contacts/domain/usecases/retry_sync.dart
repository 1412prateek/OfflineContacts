import '../repositories/contacts_repository.dart';

class RetrySync {
  const RetrySync(this._repository);
  final ContactsRepository _repository;

  Future<void> retryItem(int queueId) => _repository.retrySyncItem(queueId);
  Future<void> retryAll() => _repository.retryAllFailed();
}

