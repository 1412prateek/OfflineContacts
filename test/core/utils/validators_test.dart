import 'package:flutter_test/flutter_test.dart';
import 'package:offline_contacts/core/utils/validators.dart';

void main() {
  group('Validators.validateFirstName', () {
    test('returns error when null, empty, or whitespace', () {
      expect(Validators.validateFirstName(null), isNotNull);
      expect(Validators.validateFirstName(''), isNotNull);
      expect(Validators.validateFirstName('   '), isNotNull);
    });

    test('returns null for valid names including unicode and spaces', () {
      expect(Validators.validateFirstName('Prateek'), isNull);
      expect(Validators.validateFirstName('  José  '), isNull);
      expect(Validators.validateFirstName('Li'), isNull);
    });
  });

  group('Validators.validateEmail', () {
    test('returns error when empty or malformed', () {
      expect(Validators.validateEmail(null), isNotNull);
      expect(Validators.validateEmail(''), isNotNull);
      expect(Validators.validateEmail('   '), isNotNull);
      expect(Validators.validateEmail('plainaddress'), isNotNull);
      expect(Validators.validateEmail('@example.com'), isNotNull);
      expect(Validators.validateEmail('user@'), isNotNull);
      expect(Validators.validateEmail('user@domain'), isNotNull);
      expect(Validators.validateEmail('user name@domain.com'), isNotNull);
    });

    test('returns null for valid standard and unusual emails', () {
      expect(Validators.validateEmail('user@example.com'), isNull);
      expect(Validators.validateEmail('first.last+tag@sub.domain.co.uk'), isNull);
      expect(Validators.validateEmail("o'connor_123@example.org"), isNull);
      expect(Validators.validateEmail('  trimmed@example.com  '), isNull);
    });
  });

  group('Validators.validatePhone', () {
    test('returns error when empty, contains letters, or wrong digit count', () {
      expect(Validators.validatePhone(null), isNotNull);
      expect(Validators.validatePhone(''), isNotNull);
      expect(Validators.validatePhone('   '), isNotNull);
      expect(Validators.validatePhone('123456'), isNotNull); // 6 digits
      expect(Validators.validatePhone('1234567890123456'), isNotNull); // 16 digits
      expect(Validators.validatePhone('+1-800-FLOWERS'), isNotNull); // letters
      expect(Validators.validatePhone('123-456-7890!'), isNotNull); // invalid char
    });

    test('returns null for valid phone numbers with allowed formatting', () {
      expect(Validators.validatePhone('1234567'), isNull); // 7 digits
      expect(Validators.validatePhone('+91 98765 43210'), isNull);
      expect(Validators.validatePhone('(555) 123-4567'), isNull);
      expect(Validators.validatePhone('+44.20.7946.0958'), isNull);
      expect(Validators.validatePhone('+123456789012345'), isNull); // 15 digits
    });
  });
}

