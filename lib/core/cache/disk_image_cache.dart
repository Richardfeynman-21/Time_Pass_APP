import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

class _CachedImageMeta {
  _CachedImageMeta({
    required this.key,
    required this.file,
    required this.sizeBytes,
    required this.lastAccessedMs,
  });

  final String key;
  final File file;
  final int sizeBytes;
  int lastAccessedMs;
}

/// Bounded L2 disk cache for network images with LRU eviction, TTL expiration,
/// and single-flight download deduplication.
///
/// Respects [HttpOverrides.current] so widget tests using custom `HttpClient`
/// mocks work without changes.
class DiskImageCache {
  DiskImageCache({
    Future<Directory> Function()? directoryProvider,
    this.maxBytes = defaultMaxBytes,
    this.maxEntries = defaultMaxEntries,
    this.maxAge = defaultMaxAge,
    bool? enableDiskPersistence,
  })  : _directoryProvider = directoryProvider ?? _defaultDirectory,
        _enableDiskPersistence = enableDiskPersistence ??
            (!kIsWeb &&
                (directoryProvider != null ||
                    !Platform.environment.containsKey('FLUTTER_TEST')));

  /// Default hard cap: 60 MB on disk.
  static const int defaultMaxBytes = 60 * 1024 * 1024;

  /// Default max distinct image files on disk.
  static const int defaultMaxEntries = 250;

  /// Default max age before cached image bytes expire.
  static const Duration defaultMaxAge = Duration(days: 7);

  static const int _maxSingleFileBytes = 10 * 1024 * 1024;

  static final DiskImageCache instance = DiskImageCache();

  static Future<Directory> _defaultDirectory() async {
    final temp = await getTemporaryDirectory();
    return Directory('${temp.path}/trashly_image_cache');
  }

  final Future<Directory> Function() _directoryProvider;
  final int maxBytes;
  final int maxEntries;
  final Duration maxAge;
  final bool _enableDiskPersistence;

  final LinkedHashMap<String, _CachedImageMeta> _index =
      LinkedHashMap<String, _CachedImageMeta>();
  final Map<String, Future<Uint8List?>> _inFlight =
      <String, Future<Uint8List?>>{};
  Future<void>? _initFuture;
  Future<void>? _clearFuture;
  int _epoch = 0;
  Directory? _dir;
  int _totalBytes = 0;

  @visibleForTesting
  int get totalBytes => _totalBytes;

  @visibleForTesting
  int get entryCount => _index.length;

  Future<void> _ensureInitialized() {
    if (!_enableDiskPersistence) return Future<void>.value();
    return _initFuture ??= _initImpl();
  }

  Future<void> _initImpl() async {
    try {
      final dir = await _directoryProvider();
      if (!dir.existsSync()) {
        await dir.create(recursive: true);
      }
      _dir = dir;

      final files = <({File file, FileStat stat, String key})>[];
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name.endsWith('.part')) {
          try {
            await entity.delete();
          } catch (_) {}
          continue;
        }
        if (!name.endsWith('.bin')) continue;
        try {
          final stat = await entity.stat();
          if (stat.size <= 0) {
            await entity.delete();
            continue;
          }
          final key = name.substring(0, name.length - 4);
          files.add((file: entity, stat: stat, key: key));
        } catch (_) {}
      }

      // Oldest modified first so LinkedHashMap iteration order is LRU -> MRU.
      files.sort((a, b) => a.stat.modified.compareTo(b.stat.modified));
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      _index.clear();
      _totalBytes = 0;

      for (final item in files) {
        final modifiedMs = item.stat.modified.millisecondsSinceEpoch;
        if ((nowMs - modifiedMs) > maxAge.inMilliseconds) {
          try {
            await item.file.delete();
          } catch (_) {}
          continue;
        }
        _index[item.key] = _CachedImageMeta(
          key: item.key,
          file: item.file,
          sizeBytes: item.stat.size,
          lastAccessedMs: modifiedMs,
        );
        _totalBytes += item.stat.size;
      }

      await _evictIfNeeded();
    } catch (error) {
      debugPrint('DiskImageCache init skipped: $error');
    }
  }

  /// Generates a stable filename key, stripping volatile pre-signed query
  /// parameters while preserving resizing/variant query parameters.
  String cacheKeyForUrl(String url) {
    final uri = Uri.tryParse(url);
    final normalized = _normalizeUriForCache(uri, url);
    var hash1 = 0x811c9dc5;
    var hash2 = 0x01000193;
    for (final byte in utf8.encode(normalized)) {
      hash1 ^= byte;
      hash1 = (hash1 * 0x01000193) & 0xFFFFFFFF;
      hash2 = ((hash2 * 31) + byte) & 0xFFFFFFFF;
    }
    return 'img_${hash1.toRadixString(16).padLeft(8, '0')}_${hash2.toRadixString(16).padLeft(8, '0')}';
  }

  static const Set<String> _volatileQueryKeys = <String>{
    'x-amz-algorithm',
    'x-amz-credential',
    'x-amz-date',
    'x-amz-expires',
    'x-amz-signedheaders',
    'x-amz-signature',
    'x-amz-security-token',
    'signature',
    'expires',
    'policy',
    'key-pair-id',
    'token',
  };

  String _normalizeUriForCache(Uri? uri, String rawUrl) {
    if (uri == null) return rawUrl;
    if (uri.queryParametersAll.isEmpty) {
      return uri.replace(fragment: '').toString();
    }
    final filtered = <String, List<String>>{};
    final keys = uri.queryParametersAll.keys.toList()..sort();
    for (final key in keys) {
      if (_volatileQueryKeys.contains(key.toLowerCase())) continue;
      filtered[key] = uri.queryParametersAll[key]!;
    }
    if (filtered.isEmpty) {
      return uri.replace(query: '', fragment: '').toString();
    }
    return uri.replace(queryParameters: filtered, fragment: '').toString();
  }

  /// Reads cached bytes for [url] from disk if present and unexpired.
  Future<Uint8List?> getCachedBytes(String url) async {
    if (!_enableDiskPersistence) return null;
    await _waitForPendingClear();
    await _ensureInitialized();
    final epoch = _epoch;
    final key = cacheKeyForUrl(url);
    final meta = _index[key];
    if (meta == null) return null;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    if ((nowMs - meta.lastAccessedMs) > maxAge.inMilliseconds ||
        !meta.file.existsSync()) {
      await _removeKey(key);
      return null;
    }

    try {
      final bytes = await meta.file.readAsBytes();
      if (epoch != _epoch) return null;
      if (bytes.isEmpty) {
        await _removeKey(key);
        return null;
      }
      _touchMeta(meta, nowMs);
      return bytes;
    } catch (_) {
      if (epoch == _epoch) {
        await _removeKey(key);
      }
      return null;
    }
  }

  void _touchMeta(_CachedImageMeta meta, int nowMs) {
    _index.remove(meta.key);
    final shouldTouchFile = (nowMs - meta.lastAccessedMs) > 300000; // 5 min
    meta.lastAccessedMs = nowMs;
    _index[meta.key] = meta;
    if (shouldTouchFile) {
      unawaited(
        meta.file
            .setLastModified(DateTime.fromMillisecondsSinceEpoch(nowMs))
            .catchError((_) => meta.file),
      );
    }
  }

  /// Stores [bytes] for [url] in disk cache and enforces LRU bounds.
  Future<void> putBytes(String url, Uint8List bytes) async {
    if (!_enableDiskPersistence) return;
    if (bytes.isEmpty || bytes.length > _maxSingleFileBytes) return;
    await _waitForPendingClear();
    await _ensureInitialized();
    final dir = _dir;
    if (dir == null) return;
    final epoch = _epoch;

    final key = cacheKeyForUrl(url);
    final targetFile = File('${dir.path}/$key.bin');
    final partFile = File('${targetFile.path}.part');
    try {
      await partFile.writeAsBytes(bytes, flush: true);
      if (epoch != _epoch) {
        if (partFile.existsSync()) await partFile.delete();
        return;
      }
      if (targetFile.existsSync()) {
        await targetFile.delete();
      }
      if (epoch != _epoch) {
        if (partFile.existsSync()) await partFile.delete();
        return;
      }
      await partFile.rename(targetFile.path);
      if (epoch != _epoch) {
        if (targetFile.existsSync()) await targetFile.delete();
        return;
      }

      final existing = _index.remove(key);
      if (existing != null) {
        _totalBytes -= existing.sizeBytes;
      }
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      _index[key] = _CachedImageMeta(
        key: key,
        file: targetFile,
        sizeBytes: bytes.length,
        lastAccessedMs: nowMs,
      );
      _totalBytes += bytes.length;
      await _evictIfNeeded();
    } catch (error) {
      debugPrint('DiskImageCache write skipped: $error');
      try {
        if (partFile.existsSync()) await partFile.delete();
      } catch (_) {}
    }
  }

  Future<void> _evictIfNeeded() async {
    while ((_totalBytes > maxBytes || _index.length > maxEntries) &&
        _index.isNotEmpty) {
      final oldestKey = _index.keys.first;
      await _removeKey(oldestKey);
    }
  }

  Future<void> _removeKey(String key) async {
    final removed = _index.remove(key);
    if (removed == null) return;
    _totalBytes = (_totalBytes - removed.sizeBytes).clamp(0, 1 << 60);
    try {
      if (removed.file.existsSync()) {
        await removed.file.delete();
      }
    } catch (_) {}
  }

  /// Returns image bytes from disk cache or downloads and caches them
  /// single-flight via `dart:io` [HttpClient].
  Future<Uint8List?> getOrFetch(
    String url, {
    Map<String, String>? headers,
  }) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return Future<Uint8List?>.value(null);
    final inFlight = _inFlight[trimmed];
    if (inFlight != null) return inFlight;

    final future = _getOrFetchImpl(trimmed, headers: headers);
    _inFlight[trimmed] = future;
    future.whenComplete(() {
      if (identical(_inFlight[trimmed], future)) {
        _inFlight.remove(trimmed);
      }
    });
    return future;
  }

  Future<Uint8List?> _getOrFetchImpl(
    String url, {
    Map<String, String>? headers,
  }) async {
    final epoch = _epoch;
    final cached = await getCachedBytes(url);
    if (cached != null) return cached;

    final downloaded = await _downloadWithRedirects(url, headers: headers);
    if (downloaded != null && downloaded.isNotEmpty && epoch == _epoch) {
      unawaited(putBytes(url, downloaded));
    }
    return downloaded;
  }

  Future<Uint8List?> _downloadWithRedirects(
    String url, {
    Map<String, String>? headers,
    int maxRedirects = 4,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..autoUncompress = true;
    try {
      var currentUri = Uri.parse(url);
      var forwardHeaders = headers;

      for (var hop = 0; hop <= maxRedirects; hop++) {
        final request = await client.getUrl(currentUri);
        if (forwardHeaders != null && forwardHeaders.isNotEmpty) {
          try {
            request.followRedirects = false;
          } catch (_) {}
          forwardHeaders.forEach((k, v) {
            request.headers.set(k, v);
          });
        }
        final response = await request.close();
        final status = response.statusCode;

        if (status >= 300 && status < 400) {
          await response.drain<void>();
          final location = response.headers.value(HttpHeaders.locationHeader);
          if (location == null || location.trim().isEmpty) return null;
          final nextUri = currentUri.resolveUri(Uri.parse(location.trim()));
          final sameOrigin = nextUri.scheme == currentUri.scheme &&
              nextUri.host == currentUri.host &&
              nextUri.port == currentUri.port;
          if (!sameOrigin && forwardHeaders != null) {
            forwardHeaders = Map<String, String>.from(forwardHeaders)
              ..remove('Authorization')
              ..remove('authorization');
          }
          currentUri = nextUri;
          continue;
        }

        if (status != HttpStatus.ok) {
          await response.drain<void>();
          return null;
        }

        final contentType =
            (response.headers.contentType?.mimeType ?? '').toLowerCase();
        if (contentType.contains('text/html') ||
            contentType.contains('application/json')) {
          await response.drain<void>();
          return null;
        }

        final bytes = await consolidateHttpClientResponseBytes(response);
        return bytes.isEmpty ? null : bytes;
      }
      return null;
    } catch (_) {
      return null;
    } finally {
      try {
        client.close();
      } catch (_) {}
    }
  }

  Future<void> _waitForPendingClear() async {
    final pending = _clearFuture;
    if (pending != null) {
      await pending;
    }
  }

  /// Clears all cached images from disk, serialized against concurrent reads/writes.
  Future<void> clear() {
    if (!_enableDiskPersistence) return Future<void>.value();
    _epoch += 1;
    _index.clear();
    _totalBytes = 0;

    final previous = _clearFuture;
    final completer = Completer<void>();
    _clearFuture = completer.future;

    () async {
      try {
        if (previous != null) {
          await previous;
        }
        await _ensureInitialized();
        final dir = _dir;
        if (dir == null || !dir.existsSync()) return;
        await for (final entity in dir.list(followLinks: false)) {
          try {
            await entity.delete(recursive: true);
          } catch (_) {}
        }
      } catch (_) {
      } finally {
        if (identical(_clearFuture, completer.future)) {
          _clearFuture = null;
        }
        completer.complete();
      }
    }();

    return completer.future;
  }
}
