class AppConfig {
  const AppConfig._();

  static const String appName = 'Edufyi HR ONE';
  static const String shortAppName = 'Edufyi HR ONE';
  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'production',
  );

  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://edufyione.edufyitech.in/api/v1',
  );

  static String serverOriginFromBaseUrl(String baseUrl) {
    final uri = Uri.tryParse(baseUrl.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      return 'https://edufyione.edufyitech.in';
    }
    return uri.origin;
  }

  static const Duration connectTimeout = Duration(seconds: 15);
  static const Duration receiveTimeout = Duration(seconds: 25);
  static const Duration sendTimeout = Duration(seconds: 25);

  static const int defaultLocationUpdateIntervalSeconds = 30;
  static const Duration locationFetchTimeout = Duration(seconds: 20);
  static const double defaultGpsAccuracyThresholdMeters = 50.0;
}
