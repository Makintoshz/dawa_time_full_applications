import 'package:app/src/core/error/exceptions.dart';
import 'package:app/src/core/network/dio_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _bad(
  int status, {
  Object? data,
  Map<String, List<String>> headers = const {},
}) {
  final options = RequestOptions(path: '/x');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: options,
      statusCode: status,
      data: data,
      headers: Headers.fromMap(headers),
    ),
  );
}

void main() {
  group('mapDioException', () {
    test('429 becomes a rate-limit exception with Retry-After', () {
      final e = mapDioException(
        _bad(
          429,
          headers: {
            'retry-after': ['120'],
          },
        ),
      );
      expect(e, isA<RateLimitException>());
      expect(
        (e as RateLimitException).retryAfter,
        const Duration(seconds: 120),
      );
    });

    test('422 reads the envelope fields', () {
      final e = mapDioException(
        _bad(
          422,
          data: {
            'error': {
              'code': 'validation_failed',
              'message': 'x',
              'fields': {
                'role': ['bad'],
              },
            },
          },
        ),
      );
      expect((e as ValidationException).fieldErrors, {
        'role': ['bad'],
      });
    });

    test('status codes map to their exceptions', () {
      expect(mapDioException(_bad(401)), isA<UnauthorizedException>());
      expect(
        (mapDioException(
          _bad(
            403,
            data: {
              'error': {'code': 'https_required', 'message': 'x'},
            },
          ),
        ) as ForbiddenException).code,
        'https_required',
      );
      expect(mapDioException(_bad(404)), isA<NotFoundException>());
      expect(mapDioException(_bad(503)), isA<ServerException>());
    });

    test('connection problems become network or timeout exceptions', () {
      final options = RequestOptions(path: '/x');
      expect(
        mapDioException(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionError,
          ),
        ),
        isA<NetworkException>(),
      );
      expect(
        mapDioException(
          DioException(
            requestOptions: options,
            type: DioExceptionType.connectionTimeout,
          ),
        ),
        isA<TimeoutException>(),
      );
      expect(
        mapDioException(
          DioException(requestOptions: options, type: DioExceptionType.cancel),
        ),
        isA<CancelledException>(),
      );
    });
  });

  group('AuthInterceptor', () {
    Future<RequestOptions> intercept(TokenReader reader) async {
      final options = RequestOptions(path: '/x');
      final handler = _CapturingHandler();
      await AuthInterceptor(reader).onRequest(options, handler);
      return handler.options!;
    }

    test('adds the bearer token when one is stored', () async {
      final options = await intercept(() async => '1|abc');
      expect(options.headers['Authorization'], 'Bearer 1|abc');
    });

    test('sends no header without a token or when storage fails', () async {
      expect(
        (await intercept(() async => null)).headers
            .containsKey('Authorization'),
        isFalse,
      );
      expect(
        (await intercept(() async => throw Exception('locked'))).headers
            .containsKey('Authorization'),
        isFalse,
      );
    });
  });

  test('buildDio uses the given base URL and JSON headers', () {
    final dio = buildDio(
      baseUrl: 'https://api.example.com/api/v1',
      readToken: () async => null,
    );
    expect(dio.options.baseUrl, 'https://api.example.com/api/v1');
    expect(dio.options.headers['Accept'], 'application/json');
  });
}

class _CapturingHandler extends RequestInterceptorHandler {
  RequestOptions? options;

  @override
  void next(RequestOptions requestOptions) => options = requestOptions;
}
