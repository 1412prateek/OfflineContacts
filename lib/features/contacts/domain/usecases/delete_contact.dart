import '../repositories/contacts_repository.dart';

class DeleteContact {
  const DeleteContact(this._repository);
  final ContactsRepository _repository;

  Future<void> call(String localId) => _repository.deleteContact(localId);
}

