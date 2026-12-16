import 'package:equatable/equatable.dart';

/// Base class for typed domain/data failures.
sealed class Failure extends Equatable {
  const Failure(this.message);

  final String message;

  @override
  List<Object?> get props => [message];
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Network error. Please check your connection.']);
}

class OfflineFailure extends Failure {
  const OfflineFailure([super.message = 'You are currently offline.']);
}

class TimeoutFailure extends Failure {
  const TimeoutFailure([super.message = 'Request timed out. Please try again.']);
}

class ServerFailure extends Failure {
  const ServerFailure(this.statusCode, [String? message])
      : super(message ?? 'Server error ($statusCode).');

  final int? statusCode;

  @override
  List<Object?> get props => [statusCode, message];
}

class NotFoundFailure extends Failure {
  const NotFoundFailure([super.message = 'Requested resource was not found.']);
}

class ParseFailure extends Failure {
  const ParseFailure([super.message = 'Failed to parse server response.']);
}

class CancelledFailure extends Failure {
  const CancelledFailure([super.message = 'Request was cancelled.']);
}

class DatabaseFailure extends Failure {
  const DatabaseFailure([super.message = 'Local database operation failed.']);
}

class UnknownFailure extends Failure {
  const UnknownFailure([super.message = 'An unexpected error occurred.']);
}

/// Exception wrapper used internally in the data layer to carry a typed [Failure].
class AppException implements Exception {
  const AppException(this.failure);

  final Failure failure;

  @override
  String toString() => 'AppException(${failure.runtimeType}: ${failure.message})';
}

