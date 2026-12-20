import 'dart:async' show Timer, unawaited;
import 'dart:collection';

import 'package:material_ui/material_ui.dart';

import '../cache/local_cache_store.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import 'trashly_cached_image.dart';
import 'trashly_media_viewer.dart';

/// Shared X-style feed/thread post media preview that preserves each image's
/// natural aspect ratio without stretching or squishing.
///
/// Single images dynamically adopt their decoded aspect ratio (clamped between
/// `3:4` portrait and `2:1` landscape, up to `420dp` tall) and decode with a
/// width-only cache constraint so Skia/Flutter never distorts proportions.
class TrashlyPostMediaPreview extends StatelessWidget {
  const TrashlyPostMediaPreview({
    super.key,
    required this.imageUrls,
    this.caption,
    this.postContext,
    this.offlineFallbackLabel = 'Campus snapshot',
  });

  /// Attaches a [LocalCacheStore] so decoded image aspect ratios persist across
  /// cold restarts and feed cards do not jump in height.
  static void attachAspectRatioCache(LocalCacheStore store) {
    _AdaptiveSinglePostImageState.attachCacheStore(store);
  }

  /// Pre-decodes upcoming post images into RAM and caches single-image aspect
  /// ratios ahead of the viewport so downward scrolling has zero layout jumps.
  static void prewarmPostMedia(
    BuildContext context,
    List<String> imageUrls,
  ) {
    _AdaptiveSinglePostImageState.prewarmUrls(context, imageUrls);
  }

  static const int _kGridDecodeCacheWidth = 720;

  final List<String> imageUrls;
  final String? caption;
  final MediaViewerPostContext? postContext;
  final String offlineFallbackLabel;

  void _openViewer(BuildContext context, int index) {
    unawaited(
      showTrashlyMediaViewer(
        context,
        initialIndex: index,
        postContext: postContext,
        items: imageUrls
            .map((u) => MediaViewerItem.network(u, caption: caption))
            .toList(growable: false),
      ),
    );
  }

  Widget _buildGridTile(BuildContext context, int index, {int extraCount = 0}) {
    final textTheme = Theme.of(context).textTheme;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _openViewer(context, index),
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          TrashlyCachedImage(
            url: imageUrls[index],
            fit: BoxFit.cover,
            // Width-only cache constraint preserves natural aspect ratio cleanly.
            cacheWidth: _kGridDecodeCacheWidth,
            fadeIn: false,
            errorBuilder: (_, _, _) => _MediaErrorFallback(
              label: offlineFallbackLabel,
              iconSize: 28,
            ),
          ),
          if (extraCount > 0)
            DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.56),
              ),
              child: Center(
                child: Text(
                  '+$extraCount',
                  style: textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrls.isEmpty) return const SizedBox.shrink();
    final colors = context.trashlyColors;
    final radius = BorderRadius.circular(14);
    final count = imageUrls.length;

    if (count == 1) {
      return ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceRecessed,
            borderRadius: radius,
            border: Border.all(color: colors.border, width: 1),
          ),
          child: _AdaptiveSinglePostImage(
            url: imageUrls.first,
            offlineFallbackLabel: caption ?? offlineFallbackLabel,
            onTap: () => _openViewer(context, 0),
          ),
        ),
      );
    }

    Widget collage;
    if (count == 2) {
      collage = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _buildGridTile(context, 0)),
          const SizedBox(width: 2),
          Expanded(child: _buildGridTile(context, 1)),
        ],
      );
    } else if (count == 3) {
      collage = Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(child: _buildGridTile(context, 0)),
          const SizedBox(width: 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _buildGridTile(context, 1)),
                const SizedBox(height: 2),
                Expanded(child: _buildGridTile(context, 2)),
              ],
            ),
          ),
        ],
      );
    } else {
      final extraCount = count > 4 ? count - 4 : 0;
      collage = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _buildGridTile(context, 0)),
                const SizedBox(width: 2),
                Expanded(child: _buildGridTile(context, 1)),
              ],
            ),
          ),
          const SizedBox(height: 2),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(child: _buildGridTile(context, 2)),
                const SizedBox(width: 2),
                Expanded(
                  child: _buildGridTile(context, 3, extraCount: extraCount),
                ),
              ],
            ),
          ),
        ],
      );
    }

    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceRecessed,
          borderRadius: radius,
          border: Border.all(color: colors.border, width: 1),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final maxWidth = constraints.maxWidth.isFinite
                ? constraints.maxWidth
                : 320.0;
            final height = (maxWidth / 1.55).clamp(200.0, 280.0);
            return SizedBox(
              height: height,
              width: double.infinity,
              child: collage,
            );
          },
        ),
      ),
    );
  }
}

class _AdaptiveSinglePostImage extends StatefulWidget {
  const _AdaptiveSinglePostImage({
    required this.url,
    required this.offlineFallbackLabel,
    required this.onTap,
  });

  final String url;
  final String offlineFallbackLabel;
  final VoidCallback onTap;

  @override
  State<_AdaptiveSinglePostImage> createState() =>
      _AdaptiveSinglePostImageState();
}

class _AdaptiveSinglePostImageState extends State<_AdaptiveSinglePostImage> {
  static const int _kMaxCachedRatios = 200;
  static const int _kDecodeCacheWidth = 1080;
  static const double _kDefaultRatio = 16 / 10;
  static const double _kMinRatio = 0.75;
  static const double _kMaxRatio = 2.0;
  static const double _kMaxHeight = 420.0;

  static final LinkedHashMap<String, double> _aspectRatioCache =
      LinkedHashMap<String, double>();
  static final LinkedHashSet<String> _prewarmedKeys = LinkedHashSet<String>();
  static LocalCacheStore? _diskCache;
  static Timer? _persistTimer;

  static void prewarmUrls(BuildContext context, List<String> urls) {
    if (urls.isEmpty) return;
    final isSingle = urls.length == 1;
    final cacheWidth = isSingle
        ? _kDecodeCacheWidth
        : TrashlyPostMediaPreview._kGridDecodeCacheWidth;
    final config = createLocalImageConfiguration(context);

    final limit = urls.length > 4 ? 4 : urls.length;
    for (var i = 0; i < limit; i++) {
      final url = urls[i].trim();
      if (url.isEmpty) continue;
      final key = '$cacheWidth|$url';
      if (_prewarmedKeys.contains(key)) continue;
      if (_prewarmedKeys.length >= _kMaxCachedRatios) {
        _prewarmedKeys.remove(_prewarmedKeys.first);
      }
      _prewarmedKeys.add(key);

      final provider = TrashlyCachedImage.buildImageProvider(
        url,
        cacheWidth: cacheWidth,
      );
      final stream = provider.resolve(config);
      late final ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool _) {
          if (isSingle) {
            final w = info.image.width.toDouble();
            final h = info.image.height.toDouble();
            if (w > 0 && h > 0) {
              _rememberAspectRatio(url, w / h);
            }
          }
          stream.removeListener(listener);
        },
        onError: (_, _) {
          stream.removeListener(listener);
        },
      );
      stream.addListener(listener);
    }
  }

  /// Attaches a [LocalCacheStore] so aspect ratios persist across app restarts.
  static void attachCacheStore(LocalCacheStore store) {
    _diskCache = store;
    final entry = store.readJson<Map<String, double>>(
      'aspect_ratios_v1',
      userScoped: false,
      parser: (raw) {
        if (raw is! Map<String, dynamic>) return const <String, double>{};
        final result = <String, double>{};
        for (final item in raw.entries) {
          final val = (item.value as num?)?.toDouble();
          if (val != null && val > 0) {
            result[item.key] = val;
          }
        }
        return result;
      },
    );
    if (entry != null && entry.value.isNotEmpty) {
      for (final pair in entry.value.entries) {
        if (_aspectRatioCache.length >= _kMaxCachedRatios &&
            !_aspectRatioCache.containsKey(pair.key)) {
          _aspectRatioCache.remove(_aspectRatioCache.keys.first);
        }
        _aspectRatioCache[pair.key] = pair.value;
      }
    }
  }

  static void _rememberAspectRatio(String url, double ratio) {
    final existing = _aspectRatioCache[url];
    if (existing != null && (existing - ratio).abs() < 0.005) {
      _aspectRatioCache.remove(url);
      _aspectRatioCache[url] = existing;
      return;
    }
    if (_aspectRatioCache.containsKey(url)) {
      _aspectRatioCache.remove(url);
    } else if (_aspectRatioCache.length >= _kMaxCachedRatios) {
      _aspectRatioCache.remove(_aspectRatioCache.keys.first);
    }
    _aspectRatioCache[url] = ratio;
    final store = _diskCache;
    if (store != null) {
      _persistTimer?.cancel();
      _persistTimer = Timer(const Duration(milliseconds: 600), () {
        unawaited(
          store.writeJson(
            'aspect_ratios_v1',
            Map<String, double>.from(_aspectRatioCache),
            userScoped: false,
          ),
        );
      });
    }
  }

  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _resolvedAspectRatio;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _resolvedAspectRatio = _aspectRatioCache[widget.url];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolveImageStream();
  }

  @override
  void didUpdateWidget(covariant _AdaptiveSinglePostImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _detachListener();
      _resolvedAspectRatio = _aspectRatioCache[widget.url];
      _hasError = false;
      _resolveImageStream();
    }
  }

  void _resolveImageStream() {
    final provider = TrashlyCachedImage.buildImageProvider(
      widget.url,
      cacheWidth: _kDecodeCacheWidth,
    );
    final newStream = provider.resolve(createLocalImageConfiguration(context));
    if (identical(newStream.key, _stream?.key)) return;

    _detachListener();
    _stream = newStream;
    _listener = ImageStreamListener(
      _handleImageLoaded,
      onError: _handleImageError,
    );
    newStream.addListener(_listener!);
  }

  void _handleImageLoaded(ImageInfo info, bool synchronousCall) {
    final w = info.image.width.toDouble();
    final h = info.image.height.toDouble();
    if (w <= 0 || h <= 0) return;
    final ratio = w / h;
    _rememberAspectRatio(widget.url, ratio);
    if (!mounted) return;
    final changed =
        _resolvedAspectRatio == null ||
        (_resolvedAspectRatio! - ratio).abs() > 0.01 ||
        _hasError;
    if (changed) {
      setState(() {
        _resolvedAspectRatio = ratio;
        _hasError = false;
      });
    }
  }

  void _handleImageError(Object error, StackTrace? stackTrace) {
    if (!mounted || _hasError) return;
    setState(() => _hasError = true);
  }

  void _detachListener() {
    if (_stream != null && _listener != null) {
      _stream!.removeListener(_listener!);
    }
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _detachListener();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxWidth = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 320.0;
          final rawRatio =
              _hasError ? _kDefaultRatio : (_resolvedAspectRatio ?? _kDefaultRatio);
          final clampedRatio = rawRatio.clamp(_kMinRatio, _kMaxRatio);
          final targetHeight =
              (maxWidth / clampedRatio).clamp(150.0, _kMaxHeight);

          return SizedBox(
            width: maxWidth,
            height: targetHeight,
            child: TrashlyCachedImage(
              url: widget.url,
              fit: BoxFit.cover,
              width: maxWidth,
              height: targetHeight,
              // Width-only cache constraint avoids stretching/squishing images.
              cacheWidth: _kDecodeCacheWidth,
              fadeIn: false,
              errorBuilder: (_, _, _) => _MediaErrorFallback(
                label: widget.offlineFallbackLabel,
                iconSize: 30,
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MediaErrorFallback extends StatelessWidget {
  const _MediaErrorFallback({
    required this.label,
    this.iconSize = 28,
  });

  final String label;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    return Container(
      color: colors.surfaceRecessed,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.image_outlined,
              size: iconSize,
              color: colors.inkMuted,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colors.inkMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
