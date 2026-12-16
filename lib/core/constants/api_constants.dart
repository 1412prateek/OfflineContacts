class ApiConstants {
  const ApiConstants._();

  static const String baseUrl = 'https://dummyjson.com';
  static const int defaultPageSize = 20;
  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 12);
  static const Duration sendTimeout = Duration(seconds: 12);

  static const String usersEndpoint = '/users';
  static const String searchUsersEndpoint = '/users/search';
  static const String addUserEndpoint = '/users/add';
  static String userByIdEndpoint(int id) => '/users/$id';

  /// Sensitive fields returned by DummyJSON that must never be persisted or displayed.
  static const Set<String> sensitiveFields = {
    'password',
    'ssn',
    'ein',
    'bank',
    'crypto',
    'ip',
    'macAddress',
    'userAgent',
  };
}

