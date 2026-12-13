import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;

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

  /// Optional Firebase config via `--dart-define` when not using `google-services.json`.
  static const String _firebaseApiKey = String.fromEnvironment(
    'FIREBASE_API_KEY',
    defaultValue: '',
  );
  static const String _firebaseAppId = String.fromEnvironment(
    'FIREBASE_APP_ID',
    defaultValue: '',
  );
  static const String _firebaseMessagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
    defaultValue: '',
  );
  static const String _firebaseProjectId = String.fromEnvironment(
    'FIREBASE_PROJECT_ID',
    defaultValue: '',
  );
  static const String _firebaseStorageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
    defaultValue: '',
  );

  /// Returns [FirebaseOptions] if all required `--dart-define` Firebase values
  /// are provided; otherwise `null` (relying on `google-services.json`).
  static FirebaseOptions? get firebaseOptions {
    if (_firebaseApiKey.isEmpty ||
        _firebaseAppId.isEmpty ||
        _firebaseMessagingSenderId.isEmpty ||
        _firebaseProjectId.isEmpty) {
      return null;
    }
    return FirebaseOptions(
      apiKey: _firebaseApiKey,
      appId: _firebaseAppId,
      messagingSenderId: _firebaseMessagingSenderId,
      projectId: _firebaseProjectId,
      storageBucket:
          _firebaseStorageBucket.isEmpty ? null : _firebaseStorageBucket,
    );
  }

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
