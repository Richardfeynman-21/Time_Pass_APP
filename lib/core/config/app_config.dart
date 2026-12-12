/// Global environment configuration read from `--dart-define`.
abstract final class AppConfig {
  /// Base REST API URL (default `http://localhost:8000/api/v1`).
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:8000/api/v1',
  );

  /// Optional explicit WebSocket URL override.
  static const String _wsOverride = String.fromEnvironment(
    'WS_BASE_URL',
    defaultValue: '',
  );

  /// Demo auth toggle (`--dart-define=DEMO_AUTH=true` for offline preview).
  static const bool demoAuthMode = bool.fromEnvironment(
    'DEMO_AUTH',
    defaultValue: false,
  );

  /// Derives `ws://` or `wss://` + `/ws/realtime` from [apiBaseUrl].
  static String get wsBaseUrl {
    if (_wsOverride.isNotEmpty) {
      return _wsOverride;
    }
    final parsed = Uri.parse(apiBaseUrl);
    final wsScheme = parsed.scheme == 'https' ? 'wss' : 'ws';
    return parsed
        .replace(
          scheme: wsScheme,
          path: '/ws/realtime',
          query: null,
          fragment: null,
        )
        .toString();
  }
}
