import 'package:dio/dio.dart';

import '../error/exceptions.dart';

typedef TokenReader = Future<String?> Function();

abstract final class ApiTimeouts {
  static const Duration connect = Duration(seconds: 15);
  static const Duration receive = Duration(seconds: 30);
  static const Duration send = Duration(seconds: 30);
}

Dio buildDio({required String baseUrl, required TokenReader readToken}) {
  final dio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: ApiTimeouts.connect,
      receiveTimeout: ApiTimeouts.receive,
      sendTimeout: ApiTimeouts.send,
      headers: const {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
    ),
  );
  dio.interceptors.add(AuthInterceptor(readToken));
  return dio;
}

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._readToken);

  final TokenReader _readToken;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final token = await _readToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    } catch (_) {}
    handler.next(options);
  }
}

Future<T> guardApiCall<T>(Future<T> Function() call) async {
  try {
    return await call();
  } on DioException catch (e) {
    throw mapDioException(e);
  }
}

Exception mapDioException(DioException e) {
  switch (e.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return const TimeoutException();
    case DioExceptionType.connectionError:
      return const NetworkException();
    case DioExceptionType.cancel:
      return const CancelledException();
    case DioExceptionType.badCertificate:
      return const UnknownException('bad certificate');
    case DioExceptionType.badResponse:
      final response = e.response;
      final status = response?.statusCode ?? 0;
      final code = _errorCode(response?.data);
      return switch (status) {
        401 => const UnauthorizedException(),
        403 => ForbiddenException(code: code),
        404 => const NotFoundException(),
        422 => ValidationException(fieldErrors: _fieldErrors(response?.data)),
        429 => RateLimitException(retryAfter: _retryAfter(response?.headers)),
        >= 500 => ServerException(code: code, statusCode: status),
        _ => ServerException(code: code, statusCode: status),
      };
    case DioExceptionType.unknown:
      return const NetworkException();
  }
}

String? _errorCode(Object? data) {
  if (data is Map && data['error'] is Map) {
    final code = (data['error'] as Map)['code'];
    return code is String ? code : null;
  }
  return null;
}

Map<String, List<String>> _fieldErrors(Object? data) {
  if (data is Map && data['error'] is Map) {
    final fields = (data['error'] as Map)['fields'];
    if (fields is Map) {
      return fields.map(
        (key, value) => MapEntry(
          '$key',
          value is List ? value.map((v) => '$v').toList() : ['$value'],
        ),
      );
    }
  }
  return const {};
}

Duration? _retryAfter(Headers? headers) {
  final seconds = int.tryParse(headers?.value('retry-after') ?? '');
  return seconds == null ? null : Duration(seconds: seconds);
}
