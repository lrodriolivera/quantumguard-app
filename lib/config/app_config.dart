class AppConfig {
  AppConfig._();

  static const String appName = 'QuantumGuard';
  static const String vendor = 'Postcuantica';
  static const String appVersion = '1.0.0';

  /// API base URL. Override at build time with:
  /// `flutter build apk --dart-define=API_BASE_URL=https://.../api`
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://app.postcuantica.io/api',
  );

  static const Duration requestTimeout = Duration(seconds: 90);
  static const Duration connectTimeout = Duration(seconds: 20);

  static const int maxFileSizeBytes = 10 * 1024 * 1024;
  static const List<String> allowedExtensions = ['pdf', 'doc', 'docx', 'txt'];

  static const String webAppUrl = 'https://app.postcuantica.io';
}
