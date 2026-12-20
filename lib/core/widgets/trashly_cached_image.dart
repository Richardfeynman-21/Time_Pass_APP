import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../cache/disk_image_cache.dart';

/// Disk-cached [ImageProvider] backed by [DiskImageCache] (L2 disk) and
/// Flutter's built-in [ImageCache] (L1 RAM).
@immutable
class TrashlyCachedNetworkImageProvider
    extends ImageProvider<TrashlyCachedNetworkImageProvider> {
  const TrashlyCachedNetworkImageProvider(
    this.url, {
    this.scale = 1.0,
    this.headers,
    this.cache,
  });

  final String url;
  final double scale;
  final Map<String, String>? headers;
  final DiskImageCache? cache;

  DiskImageCache get effectiveCache => cache ?? DiskImageCache.instance;

  @override
  Future<TrashlyCachedNetworkImageProvider> obtainKey(
    ImageConfiguration configuration,
  ) {
    return SynchronousFuture<TrashlyCachedNetworkImageProvider>(this);
  }

  @override
  ImageStreamCompleter loadImage(
    TrashlyCachedNetworkImageProvider key,
    ImageDecoderCallback decode,
  ) {
    final chunkEvents = StreamController<ImageChunkEvent>();
    return MultiFrameImageStreamCompleter(
      codec: _loadAsync(key, chunkEvents, decode),
      chunkEvents: chunkEvents.stream,
      scale: key.scale,
      debugLabel: key.url,
      informationCollector: () => <DiagnosticsNode>[
        DiagnosticsProperty<ImageProvider>('Image provider', this),
        DiagnosticsProperty<TrashlyCachedNetworkImageProvider>('Image key', key),
      ],
    );
  }

  Future<ui.Codec> _loadAsync(
    TrashlyCachedNetworkImageProvider key,
    StreamController<ImageChunkEvent> chunkEvents,
    ImageDecoderCallback decode,
  ) async {
    try {
      final bytes =
          await key.effectiveCache.getOrFetch(key.url, headers: key.headers);
      if (bytes == null || bytes.isEmpty) {
        PaintingBinding.instance.imageCache.evict(key);
        throw StateError('Failed to load image bytes from ${key.url}');
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      return await decode(buffer);
    } catch (_) {
      scheduleMicrotask(() {
        PaintingBinding.instance.imageCache.evict(key);
      });
      rethrow;
    } finally {
      unawaited(chunkEvents.close());
    }
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TrashlyCachedNetworkImageProvider) return false;
    return other.url == url &&
        other.scale == scale &&
        identical(other.cache, cache);
  }

  @override
  int get hashCode => Object.hash(url, scale, cache);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'TrashlyCachedNetworkImageProvider')}("$url", scale: $scale)';
}

/// Drop-in cached replacement for `Image.network` with L1 RAM + L2 Disk LRU
/// caching, width-constrained decoding, and smooth fade-in on async load.
class TrashlyCachedImage extends StatelessWidget {
  const TrashlyCachedImage({
    super.key,
    required this.url,
    this.width,
    this.height,
    this.fit,
    this.cacheWidth,
    this.cacheHeight,
    this.headers,
    this.cache,
    this.loadingBuilder,
    this.errorBuilder,
    this.fadeIn = true,
  });

  final String url;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final int? cacheWidth;
  final int? cacheHeight;
  final Map<String, String>? headers;
  final DiskImageCache? cache;
  final ImageLoadingBuilder? loadingBuilder;
  final ImageErrorWidgetBuilder? errorBuilder;
  final bool fadeIn;

  /// Builds the [ImageProvider] wrapped in [ResizeImage] when dimensions are set.
  static ImageProvider<Object> buildImageProvider(
    String url, {
    int? cacheWidth,
    int? cacheHeight,
    Map<String, String>? headers,
    DiskImageCache? cache,
  }) {
    return ResizeImage.resizeIfNeeded(
      cacheWidth,
      cacheHeight,
      TrashlyCachedNetworkImageProvider(
        url,
        headers: headers,
        cache: cache,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = buildImageProvider(
      url,
      cacheWidth: cacheWidth,
      cacheHeight: cacheHeight,
      headers: headers,
      cache: cache,
    );

    return Image(
      image: provider,
      width: width,
      height: height,
      fit: fit,
      loadingBuilder: loadingBuilder,
      errorBuilder: errorBuilder,
      frameBuilder: (loadingBuilder != null || !fadeIn)
          ? null
          : (context, child, frame, wasSynchronouslyLoaded) {
              if (wasSynchronouslyLoaded) return child;
              return AnimatedOpacity(
                opacity: frame == null ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOut,
                child: child,
              );
            },
    );
  }
}
