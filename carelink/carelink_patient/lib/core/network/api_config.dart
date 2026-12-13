/// Central API configuration for CareLink.
///
/// Android Emulator: http://10.0.2.2:8000
/// Physical Android phone with ADB reverse: http://127.0.0.1:8000
abstract final class ApiConfig {
  static const baseUrl = String.fromEnvironment(
    'CARELINK_API_BASE_URL',
    defaultValue: 'https://carelink-flutter-dart-django-healthcare-vaih.onrender.com',
  );

  static const doctorsUrl = '$baseUrl/api/doctors/';
}
