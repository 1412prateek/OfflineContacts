import '../entities/contact.dart';
import '../repositories/contacts_repository.dart';

class UpdateContact {
  const UpdateContact(this._repository);
  final ContactsRepository _repository;

  Future<Contact?> call({
    required String localId,
    required String firstName,
    String? lastName,
    required String email,
    required String phone,
  }) =>
      _repository.updateContact(
        localId: localId,
        firstName: firstName,
        lastName: lastName,
        email: email,
        phone: phone,
      );
}

