class ServerException implements Exception {
  const ServerException({this.code, this.statusCode});
  final String? code;
  final int? statusCode;

  @override
  String toString() => 'ServerException($statusCode, $code)';
}

class NetworkException implements Exception {
  const NetworkException();
}

class TimeoutException implements Exception {
  const TimeoutException();
}

class UnauthorizedException implements Exception {
  const UnauthorizedException();
}

class ForbiddenException implements Exception {
  const ForbiddenException({this.code});
  final String? code;
}

class NotFoundException implements Exception {
  const NotFoundException();
}

class ValidationException implements Exception {
  const ValidationException({this.fieldErrors = const {}});
  final Map<String, List<String>> fieldErrors;
}

class RateLimitException implements Exception {
  const RateLimitException({this.retryAfter});
  final Duration? retryAfter;
}

class CancelledException implements Exception {
  const CancelledException();
}

class CacheException implements Exception {
  const CacheException([this.cause]);
  final Object? cause;
}

class ParsingException implements Exception {
  const ParsingException(this.detail);
  final String detail;
}

class UnknownException implements Exception {
  const UnknownException([this.detail]);
  final String? detail;
}
