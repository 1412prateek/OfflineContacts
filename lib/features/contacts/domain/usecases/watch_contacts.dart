import '../entities/contact.dart';
import '../repositories/contacts_repository.dart';

class WatchContacts {
  const WatchContacts(this._repository);
  final ContactsRepository _repository;

  Stream<List<Contact>> call() => _repository.watchContacts();
}

