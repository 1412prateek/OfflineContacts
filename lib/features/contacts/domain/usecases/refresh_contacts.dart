import '../../../../core/errors/failures.dart';
import '../repositories/contacts_repository.dart';

class RefreshContacts {
  const RefreshContacts(this._repository);
  final ContactsRepository _repository;

  Future<Failure?> call() => _repository.refreshContacts();
}

