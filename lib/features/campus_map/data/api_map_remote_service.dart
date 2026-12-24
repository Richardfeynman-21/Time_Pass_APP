import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../domain/models/campus_map_models.dart';
import '../domain/services/campus_map_services.dart';

/// Default backend endpoints for the offline campus map API.
abstract final class CampusMapEndpoints {
  static const String manifest = '/campus/map/manifest';
  static const String bundle = '/campus/map/bundle';
}

/// Production [MapRemoteService] backed by Trashly's central [ApiClient].
///
/// - Fetches bundle metadata through [ApiClient.getJson] (inherits JWT auth and
///   single-flight 401 token refresh automatically).
/// - Streams bundle downloads to disk via [ApiClient.rawDio] with HTTP `Range`
///   resume, manual redirect handling that strips `Authorization` headers on
///   cross-origin redirects (e.g. 302s to pre-signed R2/S3 URLs), and
///   throttled progress updates.
class ApiMapRemoteService implements MapRemoteService {
  ApiMapRemoteService({
    required this.apiClient,
    this.manifestPath = CampusMapEndpoints.manifest,
    this.defaultBundlePath = CampusMapEndpoints.bundle,
    this.maxRedirects = 4,
  });

  final ApiClient apiClient;
  final String manifestPath;
  final String defaultBundlePath;
  final int maxRedirects;

  @override
  Future<RemoteMapManifest> fetchLatestManifest({
    CancelToken? cancelToken,
  }) async {
    final json = await apiClient.getJson(manifestPath);
    if (json.isEmpty) {
      throw const ApiException(
        code: 'EMPTY_MANIFEST',
        message: 'Server returned an empty campus map manifest.',
      );
    }
    return RemoteMapManifest.fromJson(json);
  }

  @override
  Future<DownloadedBundleFile> downloadBundle({
    required RemoteMapManifest manifest,
    required String targetPartPath,
    required MapDownloadProgressCallback onProgress,
    CancelToken? cancelToken,
  }) async {
    final partFile = File(targetPartPath);
    await partFile.parent.create(recursive: true);

    var existingBytes = 0;
    if (partFile.existsSync()) {
      existingBytes = await partFile.length();
    }

    final initialUrl = _resolveDownloadUrl(manifest);
    final apiOrigin = Uri.tryParse(apiClient.baseUrl);
    final targetOrigin = Uri.tryParse(initialUrl);
    final isSameOrigin = apiOrigin != null &&
        targetOrigin != null &&
        apiOrigin.scheme == targetOrigin.scheme &&
        apiOrigin.host == targetOrigin.host &&
        apiOrigin.port == targetOrigin.port;

    final shouldAttachAuth = manifest.requiresAuth && isSameOrigin;
    final accessToken =
        shouldAttachAuth ? await apiClient.readAccessToken() : null;

    var currentUrl = initialUrl;
    var sendAuth = shouldAttachAuth &&
        accessToken != null &&
        accessToken.isNotEmpty;

    Response<ResponseBody>? response;
    try {
      for (var hop = 0; hop <= maxRedirects; hop++) {
        final headers = <String, dynamic>{
          if (sendAuth) 'Authorization': 'Bearer $accessToken',
          if (existingBytes > 0) 'Range': 'bytes=$existingBytes-',
        };

        final resp = await apiClient.rawDio.get<ResponseBody>(
          currentUrl,
          cancelToken: cancelToken,
          options: Options(
            responseType: ResponseType.stream,
            followRedirects: false,
            headers: headers,
            receiveTimeout: const Duration(minutes: 5),
            validateStatus: (status) =>
                status != null &&
                ((status >= 200 && status < 400) || status == 416),
          ),
        );

        final status = resp.statusCode ?? 200;
        if (status >= 300 && status < 400) {
          final location = resp.headers.value('location');
          if (location == null || location.trim().isEmpty) {
            throw const ApiException(
              code: 'INVALID_REDIRECT',
              message: 'Map download redirect is missing a Location header.',
            );
          }
          final prevUri = Uri.parse(currentUrl);
          final nextUri = prevUri.resolveUri(Uri.parse(location.trim()));
          final sameHost = nextUri.scheme == prevUri.scheme &&
              nextUri.host == prevUri.host &&
              nextUri.port == prevUri.port;
          sendAuth = sendAuth && sameHost;
          currentUrl = nextUri.toString();
          continue;
        }

        response = resp;
        break;
      }
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        throw MapDownloadCancelledException(existingBytes);
      }
      throw await _mapDioException(error, requestUrl: currentUrl);
    }

    if (response == null) {
      throw const ApiException(
        code: 'TOO_MANY_REDIRECTS',
        message: 'Too many redirects while downloading campus map.',
      );
    }

    final statusCode = response.statusCode ?? 200;
    if (statusCode == 416 && partFile.existsSync()) {
      onProgress(existingBytes, existingBytes);
      return DownloadedBundleFile(
        filePath: targetPartPath,
        totalBytes: existingBytes,
        resumed: existingBytes > 0,
      );
    }

    final isResumed = statusCode == 206 && existingBytes > 0;
    if (!isResumed) {
      existingBytes = 0;
    }

    final contentLength = int.tryParse(
          response.headers.value(Headers.contentLengthHeader) ?? '',
        ) ??
        0;
    final totalBytes = _resolveTotalBytes(
      existingBytes: existingBytes,
      contentLength: contentLength,
      contentRange: response.headers.value('content-range'),
      manifestSizeBytes: manifest.sizeBytes,
    );

    final stream = response.data?.stream;
    if (stream == null) {
      throw const ApiException(
        code: 'EMPTY_RESPONSE',
        message: 'Server returned an empty map bundle stream.',
      );
    }

    final sink = partFile.openWrite(
      mode: isResumed ? FileMode.append : FileMode.write,
    );
    var received = existingBytes;
    var lastReportAt = DateTime.fromMillisecondsSinceEpoch(0);

    try {
      await for (final chunk in stream) {
        if (cancelToken?.isCancelled == true) {
          await sink.flush();
          throw MapDownloadCancelledException(received);
        }
        sink.add(chunk);
        received += chunk.length;

        final now = DateTime.now();
        if (now.difference(lastReportAt).inMilliseconds >= 60 ||
            (totalBytes > 0 && received >= totalBytes)) {
          lastReportAt = now;
          onProgress(received, totalBytes > 0 ? totalBytes : received);
        }
      }
      await sink.flush();
    } on MapDownloadCancelledException {
      rethrow;
    } on DioException catch (error) {
      if (CancelToken.isCancel(error)) {
        await sink.flush();
        throw MapDownloadCancelledException(received);
      }
      throw await _mapDioException(error, requestUrl: currentUrl);
    } finally {
      await sink.close();
    }

    final finalTotal = received > totalBytes ? received : totalBytes;
    onProgress(received, finalTotal);
    return DownloadedBundleFile(
      filePath: targetPartPath,
      totalBytes: received,
      resumed: isResumed,
    );
  }

  String _resolveDownloadUrl(RemoteMapManifest manifest) =>
      resolveDownloadUrl(
        baseUrl: apiClient.baseUrl,
        rawDownloadUrl: manifest.downloadUrl,
        version: manifest.version,
        defaultBundlePath: defaultBundlePath,
      );

  /// Resolves a manifest `download_url` against [baseUrl] while preserving the
  /// base path prefix (e.g. `/api/v1`) for relative URLs and avoiding double
  /// prefixes or dropped path segments.
  @visibleForTesting
  static String resolveDownloadUrl({
    required String baseUrl,
    required String rawDownloadUrl,
    required int version,
    String defaultBundlePath = CampusMapEndpoints.bundle,
  }) {
    final raw = rawDownloadUrl.trim();
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }

    final base = Uri.parse(baseUrl.trim());
    final normalizedBasePath = base.path.endsWith('/')
        ? base.path.substring(0, base.path.length - 1)
        : base.path;

    if (raw.isEmpty) {
      final path = defaultBundlePath.startsWith('/')
          ? defaultBundlePath
          : '/$defaultBundlePath';
      return base
          .replace(
            path: '$normalizedBasePath$path',
            queryParameters: <String, String>{
              'version': version.toString(),
            },
          )
          .toString();
    }

    final parsedRaw = Uri.parse(raw);
    final rawPath = parsedRaw.path.startsWith('/')
        ? parsedRaw.path
        : '/${parsedRaw.path}';
    final finalPath = normalizedBasePath.isNotEmpty &&
            (rawPath == normalizedBasePath ||
                rawPath.startsWith('$normalizedBasePath/'))
        ? rawPath
        : '$normalizedBasePath$rawPath';

    return base
        .replace(
          path: finalPath,
          query: parsedRaw.hasQuery ? parsedRaw.query : null,
          fragment: parsedRaw.hasFragment ? parsedRaw.fragment : null,
        )
        .toString();
  }

  int _resolveTotalBytes({
    required int existingBytes,
    required int contentLength,
    required String? contentRange,
    required int manifestSizeBytes,
  }) {
    if (contentRange != null && contentRange.contains('/')) {
      final totalPart = contentRange.split('/').last.trim();
      final parsed = int.tryParse(totalPart);
      if (parsed != null && parsed > 0) return parsed;
    }
    if (contentLength > 0) return existingBytes + contentLength;
    return manifestSizeBytes;
  }

  Future<ApiException> _mapDioException(
    DioException error, {
    String? requestUrl,
  }) async {
    final response = error.response;
    if (response != null) {
      final statusCode = response.statusCode;
      dynamic data = response.data;
      if (data is ResponseBody) {
        data = await _tryDecodeStreamErrorBody(data);
      }
      final fallback = switch (statusCode) {
        404 => requestUrl != null
            ? 'Campus map endpoint not found (404): ${Uri.tryParse(requestUrl)?.path ?? requestUrl}'
            : 'Campus map endpoint not found (404).',
        401 || 403 => 'Not authorized to download the campus map (HTTP $statusCode).',
        _ => 'Map download failed (HTTP ${statusCode ?? 'error'}).',
      };
      return ApiException.fromResponseBody(
        statusCode: statusCode,
        data: data,
        fallbackMessage: fallback,
      );
    }
    return ApiException(
      code: 'NETWORK_ERROR',
      message: error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout
          ? 'Map download timed out. Tap Retry to resume.'
          : 'Unable to reach server. Check your connection and try again.',
    );
  }

  Future<dynamic> _tryDecodeStreamErrorBody(ResponseBody body) async {
    try {
      final bytes = <int>[];
      await for (final chunk in body.stream) {
        bytes.addAll(chunk);
        if (bytes.length > 16 * 1024) break;
      }
      if (bytes.isEmpty) return null;
      final text = utf8.decode(bytes, allowMalformed: true).trim();
      if (text.isEmpty) return null;
      return jsonDecode(text);
    } catch (_) {
      return null;
    }
  }
}
