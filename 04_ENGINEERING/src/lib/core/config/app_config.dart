class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://severokat.ru' + '/api/v1',
  );

  /// Базовый хост сервера без суффикса /api/v1 (для DarkStoreRepository)
  static String get apiHost =>
      apiBaseUrl.replaceFirst(RegExp(r'/api/v1/?$'), '');
}
