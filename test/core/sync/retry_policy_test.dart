import 'package:flutter_test/flutter_test.dart';
import 'package:offline_contacts/core/sync/retry_policy.dart';

void main() {
  group('RetryPolicy', () {
    const policy = RetryPolicy();

    test('computes exponential backoff 2, 4, 8, 16, 32s and caps at 5 min', () {
      expect(policy.delayForRetryCount(1), const Duration(seconds: 2));
      expect(policy.delayForRetryCount(2), const Duration(seconds: 4));
      expect(policy.delayForRetryCount(3), const Duration(seconds: 8));
      expect(policy.delayForRetryCount(4), const Duration(seconds: 16));
      expect(policy.delayForRetryCount(5), const Duration(seconds: 32));
      expect(policy.delayForRetryCount(10), const Duration(minutes: 5));
    });

    test('marks exceeded at maxAttempts = 5', () {
      expect(policy.hasExceededMaxAttempts(1), isFalse);
      expect(policy.hasExceededMaxAttempts(4), isFalse);
      expect(policy.hasExceededMaxAttempts(5), isTrue);
    });
  });
}

