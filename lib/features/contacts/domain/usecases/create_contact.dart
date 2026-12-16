import '../entities/contact.dart';
import '../repositories/contacts_repository.dart';

class CreateContact {
  const CreateContact(this._repository);
  final ContactsRepository _repository;

  Future<Contact> call({
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  }) =>
      _repository.createContact(
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
      );
}

