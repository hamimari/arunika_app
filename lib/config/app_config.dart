class AppConfig {
  /// API base URL. Defaults to production so a release build can't ship
  /// pointing anywhere else; for local development override it with:
  ///   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.haloarunika.com',
  );

  /// Google OAuth *web* client ID, used as `serverClientId` so Google issues
  /// ID tokens the backend accepts (its GOOGLE_WEB_CLIENT_ID). Empty hides
  /// "Masuk dengan Google":
  ///   flutter run --dart-define=GOOGLE_SERVER_CLIENT_ID=xxx.apps.googleusercontent.com
  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  // Backward-compatible alias used by DioClient and other legacy call-sites.
  static const String baseUrl = apiBaseUrl;
}
