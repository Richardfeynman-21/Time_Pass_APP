import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../session/session_provider.dart';

/// Result returned when reading a cached JSON entry from [LocalCacheStore].
@immutable
class CacheEntry<T> {
  const CacheEntry({
    required this.value,
    required this.cachedAtMs,
    required this.isExpired,
  });

  final T value;
  final int cachedAtMs;
  final bool isExpired;
}

/// Abstract structured on-device cache supporting TTL checks, user-scoped
/// isolation, and bounded per-item LRU buckets.
abstract class LocalCacheStore {
  String get userScope;

  void setUserScope(String? scope);

  CacheEntry<T>? readJson<T>(
    String key, {
    Duration? maxAge,
    bool userScoped = true,
    required T Function(dynamic data) parser,
  });

  Future<void> writeJson(
    String key,
    dynamic data, {
    bool userScoped = true,
  });

  Future<void> remove(String key, {bool userScoped = true});

  CacheEntry<T>? readLruEntry<T>(
    String bucket,
    String entryId, {
    Duration? maxAge,
    bool userScoped = true,
    required T Function(dynamic data) parser,
  });

  Future<void> writeLruEntry(
    String bucket,
    String entryId,
    dynamic data, {
    int maxEntries = 40,
    bool userScoped = true,
  });

  Future<void> removeLruEntry(
    String bucket,
    String entryId, {
    bool userScoped = true,
  });

  /// Clears all caches belonging to the current user scope (e.g., on logout).
  Future<void> clearUserCaches();

  /// Clears every Trashly structured cache entry across all scopes.
  Future<void> clearAll();
}

/// No-op cache store used in tests when [sharedPreferencesProvider] is `null`.
class NoopLocalCacheStore implements LocalCacheStore {
  @override
  String get userScope => 'anon';

  @override
  void setUserScope(String? scope) {}

  @override
  CacheEntry<T>? readJson<T>(
    String key, {
    Duration? maxAge,
    bool userScoped = true,
    required T Function(dynamic data) parser,
  }) =>
      null;

  @override
  Future<void> writeJson(
    String key,
    dynamic data, {
    bool userScoped = true,
  }) async {}

  @override
  Future<void> remove(String key, {bool userScoped = true}) async {}

  @override
  CacheEntry<T>? readLruEntry<T>(
    String bucket,
    String entryId, {
    Duration? maxAge,
    bool userScoped = true,
    required T Function(dynamic data) parser,
  }) =>
      null;

  @override
  Future<void> writeLruEntry(
    String bucket,
    String entryId,
    dynamic data, {
    int maxEntries = 40,
    bool userScoped = true,
  }) async {}

  @override
  Future<void> removeLruEntry(
    String bucket,
    String entryId, {
    bool userScoped = true,
  }) async {}

  @override
  Future<void> clearUserCaches() async {}

  @override
  Future<void> clearAll() async {}
}

/// Key-value backing interface so [PrefsLocalCacheStore] works with both
/// `SharedPreferences` and in-memory test maps identically.
abstract class CacheKeyValueBackend {
  String? getString(String key);
  Future<bool> setString(String key, String value);
  Future<bool> remove(String key);
  Set<String> getKeys();
}

class SharedPrefsBackend implements CacheKeyValueBackend {
  SharedPrefsBackend(this._prefs);

  final SharedPreferences _prefs;

  @override
  String? getString(String key) => _prefs.getString(key);

  @override
  Future<bool> setString(String key, String value) =>
      _prefs.setString(key, value);

  @override
  Future<bool> remove(String key) => _prefs.remove(key);

  @override
  Set<String> getKeys() => _prefs.getKeys();
}

class MemoryKeyValueBackend implements CacheKeyValueBackend {
  final Map<String, String> _map = <String, String>{};

  @override
  String? getString(String key) => _map[key];

  @override
  Future<bool> setString(String key, String value) async {
    _map[key] = value;
    return true;
  }

  @override
  Future<bool> remove(String key) async {
    _map.remove(key);
    return true;
  }

  @override
  Set<String> getKeys() => _map.keys.toSet();
}

/// Persistent JSON + bounded-LRU cache store backed by [CacheKeyValueBackend].
class PrefsLocalCacheStore implements LocalCacheStore {
  PrefsLocalCacheStore(
    this._backend, {
    int Function()? nowMsProvider,
  }) : _nowMs = nowMsProvider ?? (() => DateTime.now().millisecondsSinceEpoch);

  static const String _keyPrefix = 'trashly_cache_v1:';
  static const String _globalScope = '_global';
  static const int _schemaVersion = 1;

  final CacheKeyValueBackend _backend;
  final int Function() _nowMs;
  String _userScope = 'anon';

  @override
  String get userScope => _userScope;

  @override
  void setUserScope(String? scope) {
    final cleaned = (scope ?? '').trim().toLowerCase();
    _userScope = cleaned.isEmpty ? 'anon' : _sanitizeSegment(cleaned);
  }

  String _sanitizeSegment(String raw) {
    return raw.replaceAll(RegExp(r'[^a-zA-Z0-9_@.-]'), '_');
  }

  String _scopedPrefix(bool userScoped) =>
      '$_keyPrefix${userScoped ? _userScope : _globalScope}:';

  String _fullKey(String key, bool userScoped) =>
      '${_scopedPrefix(userScoped)}$key';

  String _lruIndexKey(String bucket, bool userScoped) =>
      '${_scopedPrefix(userScoped)}lru:$bucket:__index';

  String _lruItemKey(String bucket, String entryId, bool userScoped) =>
      '${_scopedPrefix(userScoped)}lru:$bucket:item:${_sanitizeSegment(entryId)}';

  @override
  CacheEntry<T>? readJson<T>(
    String key, {
    Duration? maxAge,
    bool userScoped = true,
    required T Function(dynamic data) parser,
  }) {
    final raw = _backend.getString(_fullKey(key, userScoped));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if ((decoded['v'] as num?)?.toInt() != _schemaVersion) return null;
      final ts = (decoded['ts'] as num?)?.toInt() ?? 0;
      final isExpired =
          maxAge != null && (_nowMs() - ts) > maxAge.inMilliseconds;
      final parsed = parser(decoded['data']);
      return CacheEntry<T>(
        value: parsed,
        cachedAtMs: ts,
        isExpired: isExpired,
      );
    } catch (error) {
      debugPrint('Cache read skipped for $key: $error');
      return null;
    }
  }

  @override
  Future<void> writeJson(
    String key,
    dynamic data, {
    bool userScoped = true,
  }) async {
    try {
      final envelope = jsonEncode(<String, dynamic>{
        'v': _schemaVersion,
        'ts': _nowMs(),
        'data': data,
      });
      await _backend.setString(_fullKey(key, userScoped), envelope);
    } catch (error) {
      debugPrint('Cache write failed for $key: $error');
    }
  }

  @override
  Future<void> remove(String key, {bool userScoped = true}) async {
    await _backend.remove(_fullKey(key, userScoped));
  }

  List<String> _readLruIndex(String indexKey) {
    final raw = _backend.getString(indexKey);
    if (raw == null || raw.isEmpty) return <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<dynamic>) {
        return decoded.map((e) => e.toString()).toList();
      }
    } catch (_) {}
    return <String>[];
  }

  @override
  CacheEntry<T>? readLruEntry<T>(
    String bucket,
    String entryId, {
    Duration? maxAge,
    bool userScoped = true,
    required T Function(dynamic data) parser,
  }) {
    final itemKey = _lruItemKey(bucket, entryId, userScoped);
    final raw = _backend.getString(itemKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      if ((decoded['v'] as num?)?.toInt() != _schemaVersion) return null;
      final ts = (decoded['ts'] as num?)?.toInt() ?? 0;
      final isExpired =
          maxAge != null && (_nowMs() - ts) > maxAge.inMilliseconds;
      final parsed = parser(decoded['data']);

      // Touch entry in LRU index lazily without blocking the caller.
      final indexKey = _lruIndexKey(bucket, userScoped);
      final index = _readLruIndex(indexKey);
      if (index.isNotEmpty && index.last != entryId) {
        index.remove(entryId);
        index.add(entryId);
        unawaited(_backend.setString(indexKey, jsonEncode(index)));
      }

      return CacheEntry<T>(
        value: parsed,
        cachedAtMs: ts,
        isExpired: isExpired,
      );
    } catch (error) {
      debugPrint('LRU cache read skipped for $bucket/$entryId: $error');
      return null;
    }
  }

  @override
  Future<void> writeLruEntry(
    String bucket,
    String entryId,
    dynamic data, {
    int maxEntries = 40,
    bool userScoped = true,
  }) async {
    try {
      final indexKey = _lruIndexKey(bucket, userScoped);
      final itemKey = _lruItemKey(bucket, entryId, userScoped);
      final envelope = jsonEncode(<String, dynamic>{
        'v': _schemaVersion,
        'ts': _nowMs(),
        'data': data,
      });
      await _backend.setString(itemKey, envelope);

      final index = _readLruIndex(indexKey);
      index.remove(entryId);
      index.add(entryId);

      while (index.length > maxEntries) {
        final evictedId = index.removeAt(0);
        await _backend.remove(_lruItemKey(bucket, evictedId, userScoped));
      }
      await _backend.setString(indexKey, jsonEncode(index));
    } catch (error) {
      debugPrint('LRU cache write failed for $bucket/$entryId: $error');
    }
  }

  @override
  Future<void> removeLruEntry(
    String bucket,
    String entryId, {
    bool userScoped = true,
  }) async {
    final indexKey = _lruIndexKey(bucket, userScoped);
    final itemKey = _lruItemKey(bucket, entryId, userScoped);
    await _backend.remove(itemKey);
    final index = _readLruIndex(indexKey);
    if (index.remove(entryId)) {
      await _backend.setString(indexKey, jsonEncode(index));
    }
  }

  @override
  Future<void> clearUserCaches() async {
    final prefix = _scopedPrefix(true);
    final keys = _backend.getKeys().where((k) => k.startsWith(prefix)).toList();
    for (final key in keys) {
      await _backend.remove(key);
    }
  }

  @override
  Future<void> clearAll() async {
    final keys =
        _backend.getKeys().where((k) => k.startsWith(_keyPrefix)).toList();
    for (final key in keys) {
      await _backend.remove(key);
    }
  }
}

/// Global Riverpod provider for structured local caching.
///
/// Defaults to [NoopLocalCacheStore] when `sharedPreferencesProvider` is `null`
/// (e.g. unit/widget tests unless explicitly overridden).
final localCacheStoreProvider = Provider<LocalCacheStore>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  if (prefs == null) {
    return NoopLocalCacheStore();
  }
  return PrefsLocalCacheStore(SharedPrefsBackend(prefs));
});
