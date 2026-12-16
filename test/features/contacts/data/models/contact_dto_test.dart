import 'package:flutter_test/flutter_test.dart';
import 'package:offline_contacts/features/contacts/data/models/contact_dto.dart';

void main() {
  group('ContactDto & UsersPageDto', () {
    test('parses valid user and strips sensitive fields from additionalData', () {
      final json = <String, dynamic>{
        'id': 1,
        'firstName': 'Emily',
        'lastName': 'Johnson',
        'email': 'emily@example.com',
        'phone': '+81 965-431-3024',
        'image': 'https://dummyjson.com/icon/emily/128',
        'age': 28,
        'gender': 'female',
        'company': {'name': 'Dooley, Kozey and Cronin', 'title': 'Sales Manager'},
        // Sensitive fields that MUST be stripped:
        'password': 'secret',
        'ssn': '123-45-6789',
        'ein': '12-3456789',
        'bank': {'cardNumber': '4111'},
        'crypto': {'coin': 'Bitcoin'},
        'ip': '192.168.1.1',
        'macAddress': '00:11:22:33:44:55',
        'userAgent': 'Mozilla/5.0',
      };

      final dto = ContactDto.tryFromJson(json);
      expect(dto, isNotNull);
      expect(dto!.id, 1);
      expect(dto.firstName, 'Emily');
      expect(dto.additionalData['age'], 28);
      expect(dto.additionalData['gender'], 'female');
      expect(dto.additionalData['company'], isA<Map<String, dynamic>>());

      for (final sensitive in const [
        'password',
        'ssn',
        'ein',
        'bank',
        'crypto',
        'ip',
        'macAddress',
        'userAgent',
      ]) {
        expect(dto.additionalData.containsKey(sensitive), isFalse);
      }
    });

    test('tolerates missing optional fields and skips malformed items in page', () {
      final page = UsersPageDto.fromJson({
        'users': [
          {'id': 10}, // minimal valid user
          {'firstName': 'NoId'}, // malformed: missing id
          'not-a-map', // malformed: not a map
        ],
        'total': 3,
        'skip': 0,
        'limit': 20,
      });

      expect(page.users, hasLength(1));
      expect(page.users.first.id, 10);
      expect(page.users.first.firstName, isNull);
    });
  });
}

