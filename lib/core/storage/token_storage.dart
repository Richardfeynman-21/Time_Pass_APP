import 'dart:async' show unawaited;
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Persisted authentication token pair.
class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
  });

  final String accessToken;
  final String refreshToken;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'access_token': accessToken,
        'refresh_token': refreshToken,
      };

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    return AuthTokens(
      accessToken: json['access_token'] as String? ?? '',
      refreshToken: json['refresh_token'] as String? ?? '',
    );
  }
}

/// Abstract secure token store so tests can swap in-memory implementations.
abstract class TokenStorage {
  Future<AuthTokens?> readTokens();

  Future<String?> readAccessToken();

  Future<String?> readRefreshToken();

  Future<void> saveTokens(AuthTokens tokens);

  Future<void> clearTokens();
}

/// Production [TokenStorage] backed by `flutter_secure_storage`.
class SecureTokenStorage implements TokenStorage {
  SecureTokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(),
            );

  static const String _tokensKey = 'trashly_auth_tokens_v1';

  final FlutterSecureStorage _storage;
  AuthTokens? _cachedTokens;
  bool _hasLoaded = false;
  int _generation = 0;
  Future<AuthTokens?>? _inFlightRead;

  @override
  Future<AuthTokens?> readTokens() async {
    if (_hasLoaded) return _cachedTokens;
    final inFlight = _inFlightRead;
    if (inFlight != null) return inFlight;

    final readGen = _generation;
    final future = _readFromStorage(readGen);
    _inFlightRead = future;
    unawaited(
      future.whenComplete(() {
        if (identical(_inFlightRead, future)) {
          _inFlightRead = null;
        }
      }),
    );
    return future;
  }

  Future<AuthTokens?> _readFromStorage(int readGen) async {
    final raw = await _storage.read(key: _tokensKey);
    AuthTokens? parsed;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final tokens = AuthTokens.fromJson(decoded);
        if (tokens.accessToken.isNotEmpty || tokens.refreshToken.isNotEmpty) {
          parsed = tokens;
        }
      } catch (_) {
        parsed = null;
      }
    }
    if (_generation == readGen) {
      _cachedTokens = parsed;
      _hasLoaded = true;
      return parsed;
    }
    return _cachedTokens;
  }

  @override
  Future<String?> readAccessToken() async => (await readTokens())?.accessToken;

  @override
  Future<String?> readRefreshToken() async =>
      (await readTokens())?.refreshToken;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _generation += 1;
    _cachedTokens = tokens;
    _hasLoaded = true;
    try {
      await _storage.write(
        key: _tokensKey,
        value: jsonEncode(tokens.toJson()),
      );
    } catch (_) {
      _cachedTokens = null;
      _hasLoaded = false;
      rethrow;
    }
  }

  @override
  Future<void> clearTokens() async {
    _generation += 1;
    _cachedTokens = null;
    _hasLoaded = true;
    await _storage.delete(key: _tokensKey);
  }
}

/// In-memory [TokenStorage] suitable for unit/widget tests.
class MemoryTokenStorage implements TokenStorage {
  AuthTokens? _tokens;

  @override
  Future<AuthTokens?> readTokens() async => _tokens;

  @override
  Future<String?> readAccessToken() async => _tokens?.accessToken;

  @override
  Future<String?> readRefreshToken() async => _tokens?.refreshToken;

  @override
  Future<void> saveTokens(AuthTokens tokens) async {
    _tokens = tokens;
  }

  @override
  Future<void> clearTokens() async {
    _tokens = null;
  }
}

final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);
