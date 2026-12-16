import 'dart:math';

import '../constants/app_constants.dart';

class RetryPolicy {
  const RetryPolicy({
    this.maxAttempts = AppConstants.maxSyncAttempts,
    this.maxDelay = AppConstants.maxRetryDelay,
    this.random,
  });

  final int maxAttempts;
  final Duration maxDelay;
  final Random? random;

  /// Computes `min(2^retryCount seconds, maxDelay)` with optional small jitter.
  Duration delayForRetryCount(int retryCount) {
    final exponent = retryCount < 1 ? 1 : retryCount;
    final rawSeconds = 1 << exponent.clamp(1, 20);
    final cappedSeconds = rawSeconds > maxDelay.inSeconds
        ? maxDelay.inSeconds
        : rawSeconds;

    if (random == null) {
      return Duration(seconds: cappedSeconds);
    }

    // Add up to +15% jitter in production to avoid thundering herd.
    final jitterMs = (cappedSeconds * 1000 * 0.15 * random!.nextDouble()).round();
    final totalMs = cappedSeconds * 1000 + jitterMs;
    final maxMs = maxDelay.inMilliseconds;
    return Duration(milliseconds: totalMs > maxMs ? maxMs : totalMs);
  }

  bool hasExceededMaxAttempts(int nextRetryCount) => nextRetryCount >= maxAttempts;
}

