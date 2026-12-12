import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/error/failures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('exceptions map to failures', () {
    expect(
      exceptionToFailure(const NetworkException()),
      const NetworkFailure(),
    );
    expect(
      exceptionToFailure(const TimeoutException()),
      const NetworkFailure(),
    );
    expect(
      exceptionToFailure(
        const RateLimitException(retryAfter: Duration(seconds: 5)),
      ),
      const RateLimitFailure(retryAfter: Duration(seconds: 5)),
    );
    expect(
      exceptionToFailure(
        const ServerException(code: 'server_error', statusCode: 500),
      ),
      const ServerFailure(code: 'server_error'),
    );
    expect(
      exceptionToFailure(const UnauthorizedException()),
      const AuthFailure(),
    );
    expect(exceptionToFailure(const CacheException()), const CacheFailure());
    expect(
      exceptionToFailure(const ParsingException('x')),
      const UnknownFailure(),
    );
    expect(exceptionToFailure(StateError('x')), const UnknownFailure());
  });
}
