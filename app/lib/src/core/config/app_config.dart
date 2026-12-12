final class AppConfig {
  const AppConfig._(this.apiBaseUrl);

  static const String defaultApiBaseUrl = 'http://localhost:8000';

  static const String rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: defaultApiBaseUrl,
  );

  final String apiBaseUrl;

  String get apiV1BaseUrl => '$apiBaseUrl/api/v1';

  static AppConfig resolve(String raw, {required bool isRelease}) {
    final trimmed = raw.trim().replaceFirst(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw StateError('API_BASE_URL is not a valid absolute URL.');
    }
    if (uri.scheme != 'https' && (isRelease || uri.scheme != 'http')) {
      throw StateError('API_BASE_URL must use https in release builds.');
    }
    return AppConfig._(trimmed);
  }
}
