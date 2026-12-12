import 'package:equatable/equatable.dart';

import 'exceptions.dart';

sealed class Failure extends Equatable {
  const Failure({this.code});

  final String? code;

  @override
  List<Object?> get props => [code];

  @override
  String toString() => '$runtimeType(${code ?? ''})';
}

final class ServerFailure extends Failure {
  const ServerFailure({super.code});
}

final class NetworkFailure extends Failure {
  const NetworkFailure({super.code});
}

final class AuthFailure extends Failure {
  const AuthFailure({super.code});
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure({super.code});
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure({super.code});
}

final class ValidationFailure extends Failure {
  const ValidationFailure({this.fieldErrors = const {}})
    : super(code: 'validation_failed');
  final Map<String, List<String>> fieldErrors;

  @override
  List<Object?> get props => [...super.props, fieldErrors];
}

final class RateLimitFailure extends Failure {
  const RateLimitFailure({this.retryAfter}) : super(code: 'too_many_requests');
  final Duration? retryAfter;

  @override
  List<Object?> get props => [...super.props, retryAfter];
}

final class CacheFailure extends Failure {
  const CacheFailure({super.code});
}

final class CancelledFailure extends Failure {
  const CancelledFailure();
}

final class PairingCodeInvalidFailure extends Failure {
  const PairingCodeInvalidFailure() : super(code: 'pairing_code_invalid');
}

final class UnknownFailure extends Failure {
  const UnknownFailure({super.code});
}

Failure exceptionToFailure(Object error) {
  return switch (error) {
    NetworkException() || TimeoutException() => const NetworkFailure(),
    UnauthorizedException() => const AuthFailure(),
    ForbiddenException(:final code) => ForbiddenFailure(code: code),
    NotFoundException() => const NotFoundFailure(),
    ValidationException(:final fieldErrors) => ValidationFailure(
      fieldErrors: fieldErrors,
    ),
    RateLimitException(:final retryAfter) => RateLimitFailure(
      retryAfter: retryAfter,
    ),
    CancelledException() => const CancelledFailure(),
    CacheException() => const CacheFailure(),
    ServerException(:final code) => ServerFailure(code: code),
    Failure() => error,
    _ => const UnknownFailure(),
  };
}
