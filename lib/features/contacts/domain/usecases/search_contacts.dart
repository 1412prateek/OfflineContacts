import '../entities/contact.dart';
import '../repositories/contacts_repository.dart';

class SearchContacts {
  const SearchContacts(this._repository);
  final ContactsRepository _repository;

  Stream<List<Contact>> watchLocal(String query) =>
      _repository.watchSearchContacts(query);

  Future<SearchRemoteResult> fetchRemote(
    String query, {
    required int generation,
  }) =>
      _repository.searchRemote(query, generation: generation);
}

