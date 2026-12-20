import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_compress/video_compress.dart';

import '../../features/audio/domain/models/audio_models.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';

/// Purpose string sent to `POST /media/presign`.
enum MediaUploadPurpose {
  postImage('post_image'),
  chatImage('chat_image'),
  postVideo('post_video'),
  chatVideo('chat_video');

  const MediaUploadPurpose(this.wireValue);

  final String wireValue;
}

/// Locally picked & compressed image/video ready for R2 upload.
class PreparedMediaFile {
  const PreparedMediaFile({
    required this.file,
    required this.contentType,
    required this.sizeBytes,
    required this.displayName,
    this.isVideo = false,
  });

  final File file;
  final String contentType;
  final int sizeBytes;
  final String displayName;
  final bool isVideo;
}

/// Metadata returned after presigning + uploading directly to R2.
class UploadedMediaResult {
  const UploadedMediaResult({
    required this.mediaId,
    required this.publicUrl,
  });

  final String mediaId;
  final String publicUrl;
}

/// Metadata returned by `POST /media/whisper-audio`.
class UploadedWhisperAudio {
  const UploadedWhisperAudio({
    required this.mediaId,
    required this.audioUrl,
    required this.durationSeconds,
    required this.durationLabel,
    required this.waveformBars,
  });

  final String mediaId;
  final String audioUrl;
  final int durationSeconds;
  final String durationLabel;
  final List<double> waveformBars;

  factory UploadedWhisperAudio.fromJson(Map<String, dynamic> json) {
    final payload = _unwrapAudioMap(json);
    final rawBars =
        payload['waveform_bars'] as List<dynamic>? ?? const <dynamic>[];
    final mediaId = (payload['audio_media_id'] ??
            payload['media_id'] ??
            payload['id'])
        ?.toString()
        .trim() ??
        '';
    final audioUrl = (payload['audio_url'] ??
            payload['stream_url'] ??
            payload['url'] ??
            payload['signed_url'] ??
            payload['public_url'])
        ?.toString()
        .trim() ??
        '';
    return UploadedWhisperAudio(
      mediaId: mediaId,
      audioUrl: audioUrl,
      durationSeconds: (payload['duration_seconds'] as num?)?.toInt() ?? 0,
      durationLabel: payload['duration_label'] as String? ?? '0:00',
      waveformBars: rawBars
          .whereType<num>()
          .map((n) => n.toDouble().clamp(0.1, 1.0))
          .toList(growable: false),
    );
  }
}

/// Resolved audio URL with optional same-origin auth headers for `just_audio`.
class AudioStreamSource {
  const AudioStreamSource({
    required this.url,
    this.headers,
  });

  final String url;
  final Map<String, String>? headers;
}

Map<String, dynamic> _unwrapAudioMap(Map<String, dynamic> json) {
  for (final key in const <String>['data', 'audio', 'media']) {
    final nested = json[key];
    if (nested is Map<String, dynamic>) {
      return nested;
    }
  }
  return json;
}

String? _extractAudioUrlFromJson(Map<String, dynamic> json) {
  final payload = _unwrapAudioMap(json);
  for (final key in const <String>[
    'stream_url',
    'audio_url',
    'url',
    'signed_url',
    'public_url',
  ]) {
    final candidate = payload[key]?.toString().trim();
    if (candidate != null && candidate.isNotEmpty) {
      return candidate;
    }
  }
  return null;
}

/// Client-side compression, EXIF stripping, and direct-to-R2 upload pipeline.
class MediaUploadService {
  MediaUploadService({
    required this._apiClient,
    ImagePicker? picker,
    Future<Directory> Function()? audioCacheDirectoryProvider,
  })  : _picker = picker ?? ImagePicker(),
        _audioCacheDirectoryProvider =
            audioCacheDirectoryProvider ?? _defaultAudioCacheDirectory;

  static Future<Directory> _defaultAudioCacheDirectory() async {
    final temp = await getTemporaryDirectory();
    return Directory('${temp.path}/whisper_cache');
  }

  static const int maxAudioCacheBytes = 30 * 1024 * 1024; // 30 MB
  static const int maxAudioCacheEntries = 60;
  static const Duration maxAudioCacheAge = Duration(days: 7);

  static const int maxImageBytes = 2 * 1024 * 1024; // 2 MB
  static const int maxVideoBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxAudioBytes = 1 * 1024 * 1024; // 1 MB
  static const int maxImagesPerPost = 4;
  static const int maxVideoSeconds = 30;
  static const int maxImageWidth = 1080;

  final ApiClient _apiClient;
  final ImagePicker _picker;
  final Future<Directory> Function() _audioCacheDirectoryProvider;
  final Map<String, Future<String?>> _audioCacheInFlight =
      <String, Future<String?>>{};
  final Map<String, String> _mediaIdByUrl = <String, String>{};

  /// Picks and compresses an image (`maxWidth: 1080`, JPEG 78%, `keepExif: false`, <= 2MB).
  Future<PreparedMediaFile?> pickAndCompressImage(ImageSource source) async {
    final picked = await _picker.pickImage(source: source);
    if (picked == null) return null;

    final tempDir = await getTemporaryDirectory();
    final targetPath =
        '${tempDir.path}/trashly_img_${DateTime.now().microsecondsSinceEpoch}.jpg';

    final compressedXFile = await FlutterImageCompress.compressAndGetFile(
      picked.path,
      targetPath,
      minWidth: maxImageWidth,
      minHeight: maxImageWidth,
      quality: 78,
      keepExif: false,
      format: CompressFormat.jpeg,
    );

    final file = File(compressedXFile?.path ?? picked.path);
    final sizeBytes = await file.length();
    if (sizeBytes > maxImageBytes) {
      throw const ApiException(
        code: 'MEDIA_TOO_LARGE',
        message: 'Image exceeds 2 MB even after compression.',
      );
    }

    return PreparedMediaFile(
      file: file,
      contentType: 'image/jpeg',
      sizeBytes: sizeBytes,
      displayName: picked.name,
    );
  }

  /// Picks and compresses up to 4 gallery images.
  Future<List<PreparedMediaFile>> pickMultipleImages({
    required int remainingSlots,
  }) async {
    if (remainingSlots <= 0) return const <PreparedMediaFile>[];
    final pickedList = await _picker.pickMultiImage(limit: remainingSlots);
    if (pickedList.isEmpty) return const <PreparedMediaFile>[];

    final tempDir = await getTemporaryDirectory();
    final results = <PreparedMediaFile>[];

    for (final picked in pickedList.take(remainingSlots)) {
      final targetPath =
          '${tempDir.path}/trashly_img_${DateTime.now().microsecondsSinceEpoch}_${results.length}.jpg';
      final compressed = await FlutterImageCompress.compressAndGetFile(
        picked.path,
        targetPath,
        minWidth: maxImageWidth,
        minHeight: maxImageWidth,
        quality: 78,
        keepExif: false,
        format: CompressFormat.jpeg,
      );
      final file = File(compressed?.path ?? picked.path);
      final sizeBytes = await file.length();
      if (sizeBytes > maxImageBytes) {
        throw ApiException(
          code: 'MEDIA_TOO_LARGE',
          message: '${picked.name} exceeds 2 MB after compression.',
        );
      }
      results.add(
        PreparedMediaFile(
          file: file,
          contentType: 'image/jpeg',
          sizeBytes: sizeBytes,
          displayName: picked.name,
        ),
      );
    }
    return results;
  }

  /// Compresses edited image bytes (`keepExif: false`, JPEG <= 2 MB) into a
  /// upload-ready [PreparedMediaFile].
  Future<PreparedMediaFile> prepareEditedImageBytes(
    Uint8List encodedBytes, {
    required String displayName,
  }) async {
    final tempDir = await getTemporaryDirectory();
    final targetPath =
        '${tempDir.path}/trashly_edit_${DateTime.now().microsecondsSinceEpoch}.jpg';

    Uint8List outputBytes = encodedBytes;
    for (final quality in const <int>[84, 72, 58]) {
      try {
        final compressed = await FlutterImageCompress.compressWithList(
          encodedBytes,
          minWidth: maxImageWidth,
          minHeight: maxImageWidth,
          quality: quality,
          keepExif: false,
          format: CompressFormat.jpeg,
        );
        if (compressed.isNotEmpty) {
          outputBytes = compressed;
          if (outputBytes.length <= maxImageBytes) break;
        }
      } catch (_) {
        // Fallback when platform channel is unavailable (e.g. unit tests).
        break;
      }
    }

    final file = File(targetPath);
    await file.writeAsBytes(outputBytes, flush: true);
    final sizeBytes = await file.length();
    if (sizeBytes > maxImageBytes) {
      throw const ApiException(
        code: 'MEDIA_TOO_LARGE',
        message: 'Edited image exceeds 2 MB even after compression.',
      );
    }

    final cleanName = displayName.isEmpty ? 'edited_photo.jpg' : displayName;
    return PreparedMediaFile(
      file: file,
      contentType: 'image/jpeg',
      sizeBytes: sizeBytes,
      displayName: cleanName,
    );
  }

  /// Picks a video (<= 30s), compresses to 720p H.264 MP4, and enforces <= 10 MB.
  Future<PreparedMediaFile?> pickAndCompressVideo(ImageSource source) async {
    final picked = await _picker.pickVideo(
      source: source,
      maxDuration: const Duration(seconds: maxVideoSeconds),
    );
    if (picked == null) return null;

    final info = await VideoCompress.getMediaInfo(picked.path);
    final durationMs = info.duration ?? 0;
    if (durationMs > maxVideoSeconds * 1000) {
      throw const ApiException(
        code: 'VIDEO_TOO_LONG',
        message: 'Video must be 30 seconds or shorter.',
      );
    }

    final compressed = await VideoCompress.compressVideo(
      picked.path,
      quality: VideoQuality.Res1280x720Quality,
      deleteOrigin: false,
      includeAudio: true,
    );

    final outFile = compressed?.file ?? File(picked.path);
    final sizeBytes = await outFile.length();
    if (sizeBytes > maxVideoBytes) {
      throw const ApiException(
        code: 'MEDIA_TOO_LARGE',
        message: 'Compressed video exceeds 10 MB limit.',
      );
    }

    return PreparedMediaFile(
      file: outFile,
      contentType: 'video/mp4',
      sizeBytes: sizeBytes,
      displayName: picked.name,
      isVideo: true,
    );
  }

  /// Requests a presigned R2 URL and uploads raw bytes WITHOUT Authorization header.
  Future<UploadedMediaResult> uploadViaPresign({
    required PreparedMediaFile media,
    required MediaUploadPurpose purpose,
    void Function(double progress)? onProgress,
  }) async {
    final presign = await _apiClient.postJson(
      '/media/presign',
      data: <String, dynamic>{
        'purpose': purpose.wireValue,
        'content_type': media.contentType,
        'size_bytes': media.sizeBytes,
      },
    );

    final mediaId = presign['media_id'] as String? ?? '';
    final uploadUrl = presign['upload_url'] as String? ?? '';
    final publicUrl = presign['public_url'] as String? ?? '';
    if (mediaId.isEmpty || uploadUrl.isEmpty) {
      throw const ApiException(
        code: 'UPLOAD_FAILED',
        message: 'Server did not return a valid presigned upload URL.',
      );
    }

    final bytes = await media.file.readAsBytes();
    await _apiClient.rawDio.put<void>(
      uploadUrl,
      data: Stream<List<int>>.fromIterable(<List<int>>[bytes]),
      options: Options(
        headers: <String, dynamic>{
          'Content-Type': media.contentType,
          'Content-Length': bytes.length,
        },
      ),
      onSendProgress: (sent, total) {
        if (onProgress != null && total > 0) {
          onProgress((sent / total).clamp(0.0, 1.0));
        }
      },
    );

    unawaited(_deleteTempFileIfOwned(media.file));
    return UploadedMediaResult(mediaId: mediaId, publicUrl: publicUrl);
  }

  Future<void> _deleteTempFileIfOwned(File file) async {
    try {
      final path = file.path;
      final fileName = file.uri.pathSegments.isEmpty
          ? ''
          : file.uri.pathSegments.last;
      final isOwnedTemp = fileName.startsWith('trashly_img_') ||
          fileName.startsWith('trashly_edit_') ||
          path.contains('video_compress');
      if (isOwnedTemp && file.existsSync()) {
        await file.delete();
      }
    } catch (_) {}
  }

  /// Uploads a recorded whisper voice note (<= 45s, <= 1 MB) via multipart POST.
  Future<UploadedWhisperAudio> uploadWhisperAudio({
    required File audioFile,
    required VoiceModulationMask mask,
    required int durationSeconds,
    void Function(double progress)? onProgress,
  }) async {
    if (!audioFile.existsSync()) {
      throw const ApiException(
        code: 'MEDIA_MISSING',
        message: 'Recorded audio file was not found. Please record again.',
      );
    }
    final sizeBytes = audioFile.lengthSync();
    if (sizeBytes <= 0) {
      throw const ApiException(
        code: 'MEDIA_EMPTY',
        message: 'Recorded audio is empty. Please check microphone permissions.',
      );
    }
    if (sizeBytes > maxAudioBytes) {
      throw const ApiException(
        code: 'MEDIA_TOO_LARGE',
        message: 'Whisper recording exceeds the 1 MB upload limit.',
      );
    }
    if (durationSeconds < 1 || durationSeconds > kMaxWhisperRecordingSeconds) {
      throw const ApiException(
        code: 'VALIDATION_ERROR',
        message: 'Whisper recording must be between 1 and 45 seconds.',
      );
    }

    final isWav = audioFile.path.toLowerCase().endsWith('.wav');
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final formData = FormData.fromMap(<String, dynamic>{
      'mask': mask.name,
      'duration_seconds': durationSeconds,
      'file': MultipartFile.fromBytes(
        audioFile.readAsBytesSync(),
        filename: isWav ? 'whisper_$stamp.wav' : 'whisper_$stamp.m4a',
        contentType: isWav
            ? DioMediaType('audio', 'wav')
            : DioMediaType('audio', 'mp4'),
      ),
    });

    final response = await _apiClient.postMultipart(
      '/media/whisper-audio',
      formData: formData,
      onSendProgress: (sent, total) {
        if (onProgress != null && total > 0) {
          onProgress((sent / total).clamp(0.0, 1.0));
        }
      },
    );
    final uploaded = UploadedWhisperAudio.fromJson(response);
    if (uploaded.mediaId.isEmpty && uploaded.audioUrl.isEmpty) {
      throw const ApiException(
        code: 'INVALID_RESPONSE',
        message: 'Server did not return uploaded audio metadata.',
      );
    }
    final resolvedUrl = resolvePlayableUrl(uploaded.audioUrl) ?? '';
    return UploadedWhisperAudio(
      mediaId: uploaded.mediaId,
      audioUrl: resolvedUrl,
      durationSeconds: uploaded.durationSeconds,
      durationLabel: uploaded.durationLabel,
      waveformBars: uploaded.waveformBars,
    );
  }

  /// Resolves relative media paths (e.g. `/media/audio/123`) against `apiBaseUrl`.
  String? resolvePlayableUrl(String? rawUrl) {
    final trimmed = rawUrl?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final parsed = Uri.tryParse(trimmed);
    if (parsed == null) return null;
    if (parsed.hasScheme) {
      return parsed.toString();
    }
    final baseUri = Uri.tryParse(_apiClient.baseUrl);
    if (baseUri == null) return null;
    return baseUri.resolveUri(parsed).toString();
  }

  /// Joins an API route path (like `/media/audio/123`) onto `_apiClient.baseUrl`
  /// while preserving its base path prefix (such as `/api/v1`).
  String? _resolveApiEndpointUrl(String relativeEndpoint) {
    final baseTrimmed = _apiClient.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final path =
        relativeEndpoint.startsWith('/') ? relativeEndpoint : '/$relativeEndpoint';
    return '$baseTrimmed$path';
  }

  /// Resolves a fresh stream URL for a whisper audio media ID when needed.
  Future<String?> fetchAudioStreamUrl(String mediaId) async {
    final trimmedId = mediaId.trim();
    if (trimmedId.isEmpty) return null;
    try {
      final response = await _apiClient.getJson('/media/audio/$trimmedId');
      final raw = _extractAudioUrlFromJson(response);
      return resolvePlayableUrl(raw);
    } on ApiException catch (error) {
      // If the backend serves binary audio directly from `/api/v1/media/audio/{id}`
      // rather than a JSON `{ stream_url }` envelope, stream that API URL directly.
      if (error.code == 'INVALID_RESPONSE') {
        return _resolveApiEndpointUrl('/media/audio/$trimmedId');
      }
      debugPrint('Failed to resolve audio stream URL: ${error.message}');
      return null;
    } catch (error) {
      debugPrint('Failed to resolve audio stream URL: $error');
      return null;
    }
  }

  bool _isSameOriginUrl(String url) {
    final resolvedUri = Uri.tryParse(url);
    final baseUri = Uri.tryParse(_apiClient.baseUrl);
    if (resolvedUri == null || baseUri == null) return false;
    return resolvedUri.scheme == baseUri.scheme &&
        resolvedUri.host == baseUri.host &&
        resolvedUri.port == baseUri.port;
  }

  /// Resolves a playable URL + optional same-origin auth header for `just_audio`.
  Future<AudioStreamSource?> resolvePlayableAudioSource({
    String? audioUrl,
    String? mediaId,
  }) async {
    final trimmedMediaId = mediaId?.trim() ?? '';
    var resolved = resolvePlayableUrl(audioUrl);
    if (resolved == null && trimmedMediaId.isNotEmpty) {
      final cachedFile = await _findCachedAudioByMediaId(trimmedMediaId);
      if (cachedFile != null) {
        return AudioStreamSource(url: Uri.file(cachedFile.path).toString());
      }
      resolved = await fetchAudioStreamUrl(trimmedMediaId);
    }
    if (resolved == null || resolved.isEmpty) return null;

    if (trimmedMediaId.isNotEmpty) {
      _mediaIdByUrl[resolved] = trimmedMediaId;
    }

    Map<String, String>? headers;
    if (_isSameOriginUrl(resolved)) {
      final token = await _apiClient.readAccessToken();
      if (token != null && token.isNotEmpty) {
        headers = <String, String>{'Authorization': 'Bearer $token'};
      }
    }
    return AudioStreamSource(url: resolved, headers: headers);
  }

  Future<File?> _findCachedAudioByMediaId(String mediaId) async {
    try {
      final cacheDir = await _audioCacheDirectoryProvider();
      if (!cacheDir.existsSync()) return null;
      final existing =
          _findExistingCachedAudio(cacheDir, _mediaIdCacheKey(mediaId));
      if (existing == null) return null;
      final modified = existing.lastModifiedSync();
      if (DateTime.now().difference(modified) > maxAudioCacheAge) {
        await existing.delete();
        return null;
      }
      return existing;
    } catch (_) {
      return null;
    }
  }

  String _mediaIdCacheKey(String mediaId) {
    final safe = mediaId.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    return 'wh_id_$safe';
  }

  /// Downloads remote whisper audio into app-private cache storage and returns
  /// the local file path so ExoPlayer/`just_audio` can play offline/reliably
  /// without local HTTP proxies, redirect auth leaks, or range-header failures.
  Future<String?> downloadAudioToCache(
    String url, {
    Map<String, String>? headers,
  }) {
    final inFlight = _audioCacheInFlight[url];
    if (inFlight != null) return inFlight;

    final future = _downloadAudioToCacheImpl(url, headers: headers);
    _audioCacheInFlight[url] = future;
    future.whenComplete(() {
      if (identical(_audioCacheInFlight[url], future)) {
        _audioCacheInFlight.remove(url);
      }
    });
    return future;
  }

  Future<String?> _downloadAudioToCacheImpl(
    String url, {
    Map<String, String>? headers,
  }) async {
    try {
      final cacheDir = await _audioCacheDirectoryProvider();
      if (!cacheDir.existsSync()) {
        await cacheDir.create(recursive: true);
      }

      final associatedMediaId = _mediaIdByUrl[url];
      final cacheKey = (associatedMediaId != null && associatedMediaId.isNotEmpty)
          ? _mediaIdCacheKey(associatedMediaId)
          : _stableCacheKey(url);
      final existing = _findExistingCachedAudio(cacheDir, cacheKey) ??
          ((associatedMediaId != null && associatedMediaId.isNotEmpty)
              ? _findExistingCachedAudio(cacheDir, _stableCacheKey(url))
              : null);
      if (existing != null) {
        final now = DateTime.now();
        try {
          final modified = existing.lastModifiedSync();
          if (now.difference(modified) > maxAudioCacheAge) {
            await existing.delete();
          } else {
            if (now.difference(modified) > const Duration(minutes: 5)) {
              unawaited(existing.setLastModified(now).catchError((_) => existing));
            }
            return existing.path;
          }
        } catch (_) {
          return existing.path;
        }
      }

      final withAuth =
          (headers != null && headers.containsKey('Authorization')) ||
              _isSameOriginUrl(url);
      final downloaded = await _apiClient.downloadBytes(url, withAuth: withAuth);
      final bytes = downloaded.bytes;
      if (bytes.isEmpty) return null;

      final ct = (downloaded.contentType ?? '').toLowerCase();
      if (ct.contains('application/json') || ct.contains('text/html')) {
        return null;
      }

      final ext = _audioExtensionFor(ct, url);
      final targetFile = File('${cacheDir.path}/$cacheKey$ext');
      final tmpFile = File('${targetFile.path}.part');
      await tmpFile.writeAsBytes(bytes, flush: true);
      if (targetFile.existsSync()) {
        await targetFile.delete();
      }
      await tmpFile.rename(targetFile.path);
      unawaited(_evictAudioCacheIfNeeded(cacheDir));
      return targetFile.path;
    } catch (error) {
      debugPrint('Failed to cache whisper audio: $error');
      return null;
    }
  }

  Future<void> _evictAudioCacheIfNeeded(Directory cacheDir) async {
    try {
      if (!cacheDir.existsSync()) return;
      final nowMs = DateTime.now().millisecondsSinceEpoch;
      final entries = <({File file, int size, int modifiedMs})>[];
      var totalBytes = 0;

      await for (final entity in cacheDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (name.endsWith('.part')) {
          try {
            await entity.delete();
          } catch (_) {}
          continue;
        }
        try {
          final stat = await entity.stat();
          final modifiedMs = stat.modified.millisecondsSinceEpoch;
          if (stat.size <= 0 ||
              (nowMs - modifiedMs) > maxAudioCacheAge.inMilliseconds) {
            await entity.delete();
            continue;
          }
          entries.add((file: entity, size: stat.size, modifiedMs: modifiedMs));
          totalBytes += stat.size;
        } catch (_) {}
      }

      if (totalBytes <= maxAudioCacheBytes &&
          entries.length <= maxAudioCacheEntries) {
        return;
      }

      entries.sort((a, b) => a.modifiedMs.compareTo(b.modifiedMs));
      var count = entries.length;
      for (final entry in entries) {
        if (totalBytes <= maxAudioCacheBytes && count <= maxAudioCacheEntries) {
          break;
        }
        try {
          await entry.file.delete();
          totalBytes -= entry.size;
          count -= 1;
        } catch (_) {}
      }
    } catch (_) {}
  }

  /// Clears all cached whisper audio files (e.g. on logout/account deletion).
  Future<void> clearAudioCache() async {
    _mediaIdByUrl.clear();
    try {
      final cacheDir = await _audioCacheDirectoryProvider();
      if (cacheDir.existsSync()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (_) {}
  }

  /// Removes stale temporary upload compression files older than [maxAge].
  Future<void> cleanupStaleTempUploads({
    Duration maxAge = const Duration(hours: 24),
  }) async {
    if (kIsWeb) return;
    try {
      final tempDir = await getTemporaryDirectory();
      if (!tempDir.existsSync()) return;
      final cutoffMs =
          DateTime.now().millisecondsSinceEpoch - maxAge.inMilliseconds;
      await for (final entity in tempDir.list(followLinks: false)) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.last;
        if (!name.startsWith('trashly_img_') &&
            !name.startsWith('trashly_edit_')) {
          continue;
        }
        try {
          final stat = await entity.stat();
          if (stat.modified.millisecondsSinceEpoch < cutoffMs) {
            await entity.delete();
          }
        } catch (_) {}
      }
    } catch (_) {}
  }

  String _stableCacheKey(String url) {
    final uri = Uri.tryParse(url);
    // Strip volatile S3/R2 query signature parameters so cached clips reuse cleanly.
    final normalized = uri != null
        ? uri.replace(query: '', fragment: '').toString()
        : url;
    var hash1 = 0x811c9dc5;
    var hash2 = 0x01000193;
    for (final byte in utf8.encode(normalized)) {
      hash1 ^= byte;
      hash1 = (hash1 * 0x01000193) & 0xFFFFFFFF;
      hash2 = ((hash2 * 31) + byte) & 0xFFFFFFFF;
    }
    return 'wh_${hash1.toRadixString(16).padLeft(8, '0')}_${hash2.toRadixString(16).padLeft(8, '0')}';
  }

  File? _findExistingCachedAudio(Directory cacheDir, String cacheKey) {
    for (final ext in const <String>[
      '.m4a',
      '.mp4',
      '.aac',
      '.mp3',
      '.ogg',
      '.wav',
      '.webm',
    ]) {
      final candidate = File('${cacheDir.path}/$cacheKey$ext');
      if (candidate.existsSync() && candidate.lengthSync() > 0) {
        return candidate;
      }
    }
    return null;
  }

  String _audioExtensionFor(String contentType, String url) {
    if (contentType.contains('mpeg') || contentType.contains('mp3')) {
      return '.mp3';
    }
    if (contentType.contains('ogg')) return '.ogg';
    if (contentType.contains('wav')) return '.wav';
    if (contentType.contains('webm')) return '.webm';
    if (contentType.contains('aac')) return '.aac';
    if (contentType.contains('mp4') || contentType.contains('m4a')) {
      return '.m4a';
    }
    final path = (Uri.tryParse(url)?.path ?? '').toLowerCase();
    for (final ext in const <String>[
      '.m4a',
      '.mp4',
      '.aac',
      '.mp3',
      '.ogg',
      '.wav',
      '.webm',
    ]) {
      if (path.endsWith(ext)) return ext;
    }
    return '.m4a';
  }
}

final mediaUploadServiceProvider = Provider<MediaUploadService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return MediaUploadService(apiClient: apiClient);
});
