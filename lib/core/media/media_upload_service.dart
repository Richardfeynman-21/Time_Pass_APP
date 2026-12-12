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
    final rawBars = json['waveform_bars'] as List<dynamic>? ?? const <dynamic>[];
    return UploadedWhisperAudio(
      mediaId: json['media_id'] as String? ?? '',
      audioUrl: json['audio_url'] as String? ?? '',
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      durationLabel: json['duration_label'] as String? ?? '0:00',
      waveformBars: rawBars
          .whereType<num>()
          .map((n) => n.toDouble().clamp(0.1, 1.0))
          .toList(growable: false),
    );
  }
}

/// Client-side compression, EXIF stripping, and direct-to-R2 upload pipeline.
class MediaUploadService {
  MediaUploadService({
    required this._apiClient,
    ImagePicker? picker,
  }) : _picker = picker ?? ImagePicker();

  static const int maxImageBytes = 2 * 1024 * 1024; // 2 MB
  static const int maxVideoBytes = 10 * 1024 * 1024; // 10 MB
  static const int maxAudioBytes = 1 * 1024 * 1024; // 1 MB
  static const int maxImagesPerPost = 4;
  static const int maxVideoSeconds = 30;
  static const int maxImageWidth = 1080;

  final ApiClient _apiClient;
  final ImagePicker _picker;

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

    return UploadedMediaResult(mediaId: mediaId, publicUrl: publicUrl);
  }

  /// Uploads a recorded whisper voice note (<= 45s, <= 1 MB) via multipart POST.
  Future<UploadedWhisperAudio> uploadWhisperAudio({
    required File audioFile,
    required VoiceModulationMask mask,
    required int durationSeconds,
    void Function(double progress)? onProgress,
  }) async {
    final sizeBytes = audioFile.lengthSync();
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

    final formData = FormData.fromMap(<String, dynamic>{
      'mask': mask.name,
      'duration_seconds': durationSeconds,
      'file': MultipartFile.fromBytes(
        audioFile.readAsBytesSync(),
        filename: 'whisper_${DateTime.now().millisecondsSinceEpoch}.m4a',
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
    return UploadedWhisperAudio.fromJson(response);
  }

  /// Resolves a fresh stream URL for a whisper audio media ID when needed.
  Future<String?> fetchAudioStreamUrl(String mediaId) async {
    try {
      final response = await _apiClient.getJson('/media/audio/$mediaId');
      return response['stream_url'] as String?;
    } catch (error) {
      debugPrint('Failed to resolve audio stream URL: $error');
      return null;
    }
  }
}

final mediaUploadServiceProvider = Provider<MediaUploadService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return MediaUploadService(apiClient: apiClient);
});
