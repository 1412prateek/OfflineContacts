import '../entities/contact.dart';
import '../repositories/contacts_repository.dart';

class WatchContact {
  const WatchContact(this._repository);
  final ContactsRepository _repository;

  Stream<Contact?> call(String localId) => _repository.watchContact(localId);
}

