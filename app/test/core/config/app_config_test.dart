import 'package:app/src/core/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'debug accepts http and builds the v1 base without a trailing slash',
    () {
      final config = AppConfig.resolve(
        'http://10.0.2.2:8000/',
        isRelease: false,
      );
      expect(config.apiBaseUrl, 'http://10.0.2.2:8000');
      expect(config.apiV1BaseUrl, 'http://10.0.2.2:8000/api/v1');
    },
  );

  test('release refuses a non-https URL', () {
    expect(
      () => AppConfig.resolve('http://api.example.com', isRelease: true),
      throwsStateError,
    );
  });

  test('release accepts https', () {
    expect(
      AppConfig.resolve(
        'https://api.example.com',
        isRelease: true,
      ).apiV1BaseUrl,
      'https://api.example.com/api/v1',
    );
  });

  test('invalid or non-http schemes are refused', () {
    expect(
      () => AppConfig.resolve('not a url', isRelease: false),
      throwsStateError,
    );
    expect(
      () => AppConfig.resolve('ftp://host', isRelease: false),
      throwsStateError,
    );
  });

  test('the default points at the local backend', () {
    expect(AppConfig.defaultApiBaseUrl, 'http://localhost:8000');
  });
}
