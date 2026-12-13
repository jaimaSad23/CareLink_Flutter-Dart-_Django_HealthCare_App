/// Central API configuration for CareLink.
///
/// Android Emulator: http://10.0.2.2:8000
/// Physical Android phone with ADB reverse: http://127.0.0.1:8000
abstract final class ApiConfig {
  static const _configuredBaseUrl = String.fromEnvironment(
    'CARELINK_API_BASE_URL',
    defaultValue: 'http://127.0.0.1:8000',
  );

  // Avoid double slashes when a deployed URL is supplied with a trailing slash.
  static final String baseUrl = _configuredBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
  static String get doctorsUrl => '$baseUrl/api/doctors/';
}
