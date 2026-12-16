import '../../../../core/errors/failures.dart';
import '../repositories/contacts_repository.dart';

class LoadNextPage {
  const LoadNextPage(this._repository);
  final ContactsRepository _repository;

  Future<Failure?> call() => _repository.loadNextPage();
  Future<PaginationState> getPaginationState() =>
      _repository.getPaginationState();
  Future<bool> hasAnyVisibleContacts() => _repository.hasAnyVisibleContacts();
}

