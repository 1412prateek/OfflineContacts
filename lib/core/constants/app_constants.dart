class AppConstants {
  const AppConstants._();

  static const int pageSize = 20;
  static const Duration searchDebounce = Duration(milliseconds: 350);
  static const int maxSyncAttempts = 5;
  static const Duration maxRetryDelay = Duration(minutes: 5);
  static const double scrollLoadThresholdPx = 200.0;
}

