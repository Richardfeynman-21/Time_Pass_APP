import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import '../theme/app_typography.dart';
import 'trashly_cached_image.dart';
import 'trashly_icon_button.dart';

/// Descriptor for a single image item rendered by [TrashlyMediaViewer].
@immutable
class MediaViewerItem {
  const MediaViewerItem._({
    this.networkUrl,
    this.file,
    this.caption,
  });

  const MediaViewerItem.network(
    String url, {
    String? caption,
  }) : this._(networkUrl: url, caption: caption);

  const MediaViewerItem.file(
    File file, {
    String? caption,
  }) : this._(file: file, caption: caption);

  final String? networkUrl;
  final File? file;
  final String? caption;
}

/// Optional post/thread metadata & quick actions rendered in the X-style
/// translucent bottom bar of [TrashlyMediaViewer].
@immutable
class MediaViewerPostContext {
  const MediaViewerPostContext({
    this.authorHandle,
    this.authorMeta,
    this.bodyText,
    this.score = 0,
    this.isLiked = false,
    this.commentCount = 0,
    this.isBookmarked = false,
    this.onLike,
    this.onComment,
    this.onBookmark,
    this.onShare,
  });

  final String? authorHandle;
  final String? authorMeta;
  final String? bodyText;
  final int score;
  final bool isLiked;
  final int commentCount;
  final bool isBookmarked;
  final VoidCallback? onLike;
  final VoidCallback? onComment;
  final VoidCallback? onBookmark;
  final VoidCallback? onShare;
}

/// Opens the X-style full-screen zoomable media viewer modal.
Future<void> showTrashlyMediaViewer(
  BuildContext context, {
  required List<MediaViewerItem> items,
  int initialIndex = 0,
  MediaViewerPostContext? postContext,
}) {
  if (items.isEmpty) return Future<void>.value();
  final safeIndex = initialIndex.clamp(0, items.length - 1);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierColor: Colors.transparent,
      pageBuilder: (_, _, _) => TrashlyMediaViewer(
        items: items,
        initialIndex: safeIndex,
        postContext: postContext,
      ),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        child: child,
      ),
    ),
  );
}

/// X (Twitter)-inspired full-screen pinch-to-zoom, double-tap zoom,
/// swipe-down-to-dismiss gallery viewer with frosted top/bottom overlay bars.
class TrashlyMediaViewer extends StatefulWidget {
  const TrashlyMediaViewer({
    super.key,
    required this.items,
    this.initialIndex = 0,
    this.postContext,
  });

  final List<MediaViewerItem> items;
  final int initialIndex;
  final MediaViewerPostContext? postContext;

  @override
  State<TrashlyMediaViewer> createState() => _TrashlyMediaViewerState();
}

class _TrashlyMediaViewerState extends State<TrashlyMediaViewer>
    with SingleTickerProviderStateMixin {
  late final PageController _pageController;
  late int _currentIndex;
  bool _showChrome = true;
  bool _isZoomed = false;

  // Vertical swipe-to-dismiss state (X-style)
  double _dragOffsetY = 0.0;
  late bool _liked;
  late int _score;
  late bool _bookmarked;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.items.length - 1);
    _pageController = PageController(initialPage: _currentIndex);
    _liked = widget.postContext?.isLiked ?? false;
    _score = widget.postContext?.score ?? 0;
    _bookmarked = widget.postContext?.isBookmarked ?? false;
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _toggleChrome() {
    setState(() => _showChrome = !_showChrome);
  }

  void _handleVerticalDragUpdate(DragUpdateDetails details) {
    if (_isZoomed) return;
    setState(() {
      _dragOffsetY += details.delta.dy;
    });
  }

  void _handleVerticalDragEnd(DragEndDetails details) {
    if (_isZoomed) return;
    final velocity = details.primaryVelocity ?? 0.0;
    if (_dragOffsetY.abs() > 120 || velocity.abs() > 750) {
      unawaited(Navigator.of(context).maybePop());
      return;
    }
    setState(() => _dragOffsetY = 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final currentCaption = widget.items[_currentIndex].caption?.trim();
    final bodyText = widget.postContext?.bodyText?.trim();
    final displayText = (bodyText != null && bodyText.isNotEmpty)
        ? bodyText
        : currentCaption;
    final hasPostContext = widget.postContext != null;
    final hasCaption = displayText != null && displayText.isNotEmpty;

    final dragProgress = (_dragOffsetY.abs() / 280).clamp(0.0, 1.0);
    final bgOpacity = (1.0 - dragProgress * 0.65).clamp(0.25, 1.0);
    final imageScale = (1.0 - dragProgress * 0.14).clamp(0.84, 1.0);
    final chromeVisible = _showChrome && _dragOffsetY.abs() < 12;

    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: bgOpacity),
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Transform.translate(
              offset: Offset(0, _dragOffsetY),
              child: Transform.scale(
                scale: imageScale,
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onVerticalDragUpdate:
                      _isZoomed ? null : _handleVerticalDragUpdate,
                  onVerticalDragEnd: _isZoomed ? null : _handleVerticalDragEnd,
                  child: PageView.builder(
                    controller: _pageController,
                    physics: _isZoomed
                        ? const NeverScrollableScrollPhysics()
                        : const BouncingScrollPhysics(),
                    itemCount: widget.items.length,
                    onPageChanged: (index) {
                      setState(() {
                        _currentIndex = index;
                        _isZoomed = false;
                      });
                    },
                    itemBuilder: (context, index) {
                      return _ZoomableMediaSlide(
                        item: widget.items[index],
                        onSingleTap: _toggleChrome,
                        onZoomChanged: (zoomed) {
                          if (zoomed != _isZoomed && mounted) {
                            setState(() => _isZoomed = zoomed);
                          }
                        },
                      );
                    },
                  ),
                ),
              ),
            ),

            // X-Style Blurred Top Overlay Header
            IgnorePointer(
              ignoring: !chromeVisible,
              child: AnimatedOpacity(
                opacity: chromeVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ClipRect(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.42),
                          border: Border(
                            bottom: BorderSide(
                              color: Colors.white.withValues(alpha: 0.08),
                              width: 0.5,
                            ),
                          ),
                        ),
                        child: SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.xs,
                              vertical: AppSpacing.xxs,
                            ),
                            child: Row(
                              children: <Widget>[
                                TrashlyIconButton(
                                  icon: Icons.arrow_back,
                                  semanticLabel: 'Close media viewer',
                                  visualSize: AppSpacing.minTouchTarget,
                                  iconSize: 22,
                                  iconColor: Colors.white,
                                  onPressed: () => unawaited(
                                    Navigator.of(context).maybePop(),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xxs),
                                if (widget.postContext?.authorHandle != null)
                                  Expanded(
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          widget.postContext!.authorHandle!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                        if (widget.postContext?.authorMeta !=
                                            null)
                                          Text(
                                            widget.postContext!.authorMeta!,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelSmall
                                                ?.copyWith(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.72),
                                                ),
                                          ),
                                      ],
                                    ),
                                  )
                                else
                                  const Spacer(),
                                if (widget.items.length > 1)
                                  Container(
                                    margin: const EdgeInsets.only(
                                      right: AppSpacing.xs,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.14),
                                      borderRadius: AppRadius.fullAll,
                                    ),
                                    child: Text(
                                      '${_currentIndex + 1} / ${widget.items.length}',
                                      style: AppTypography.tabular(
                                        Theme.of(context)
                                                .textTheme
                                                .labelMedium ??
                                            const TextStyle(fontSize: 12),
                                      ).copyWith(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // X-Style Blurred Bottom Caption & Engagement Overlay
            if (hasCaption || hasPostContext)
              IgnorePointer(
                ignoring: !chromeVisible,
                child: AnimatedOpacity(
                  opacity: chromeVisible ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 180),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.56),
                            border: Border(
                              top: BorderSide(
                                color: Colors.white.withValues(alpha: 0.1),
                                width: 0.5,
                              ),
                            ),
                          ),
                          child: SafeArea(
                            top: false,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.sm,
                                AppSpacing.md,
                                AppSpacing.sm,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  if (hasCaption)
                                    Text(
                                      displayText,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium
                                          ?.copyWith(
                                            color: Colors.white,
                                            height: 1.35,
                                          ),
                                    ),
                                  if (hasPostContext) ...<Widget>[
                                    if (hasCaption)
                                      const SizedBox(height: AppSpacing.xs),
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: <Widget>[
                                        _ViewerActionPill(
                                          icon: Icons.chat_bubble_outline,
                                          label:
                                              '${widget.postContext!.commentCount}',
                                          onTap: () {
                                            Navigator.of(context).pop();
                                            widget.postContext!.onComment
                                                ?.call();
                                          },
                                        ),
                                        _ViewerActionPill(
                                          icon: _liked
                                              ? Icons.favorite
                                              : Icons.favorite_border,
                                          label: '$_score',
                                          activeColor:
                                              const Color(0xFFF91880),
                                          isActive: _liked,
                                          onTap: () {
                                            unawaited(
                                              HapticFeedback.lightImpact(),
                                            );
                                            setState(() {
                                              _liked = !_liked;
                                              _score += _liked ? 1 : -1;
                                            });
                                            widget.postContext!.onLike?.call();
                                          },
                                        ),
                                        _ViewerActionPill(
                                          icon: _bookmarked
                                              ? Icons.bookmark
                                              : Icons.bookmark_border,
                                          isActive: _bookmarked,
                                          activeColor:
                                              const Color(0xFF1D9BF0),
                                          onTap: () {
                                            unawaited(
                                              HapticFeedback.selectionClick(),
                                            );
                                            setState(
                                              () => _bookmarked = !_bookmarked,
                                            );
                                            widget.postContext!.onBookmark
                                                ?.call();
                                          },
                                        ),
                                        _ViewerActionPill(
                                          icon: Icons.share_outlined,
                                          onTap: () => widget
                                              .postContext!.onShare
                                              ?.call(),
                                        ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ViewerActionPill extends StatelessWidget {
  const _ViewerActionPill({
    required this.icon,
    this.label,
    this.isActive = false,
    this.activeColor,
    required this.onTap,
  });

  final IconData icon;
  final String? label;
  final bool isActive;
  final Color? activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = isActive
        ? (activeColor ?? Colors.white)
        : Colors.white.withValues(alpha: 0.85);
    return InkWell(
      onTap: onTap,
      borderRadius: AppRadius.fullAll,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 40, minWidth: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 20, color: color),
              if (label != null) ...<Widget>[
                const SizedBox(width: 6),
                Text(
                  label!,
                  style: AppTypography.tabular(
                    Theme.of(context).textTheme.labelMedium ??
                        const TextStyle(fontSize: 13),
                  ).copyWith(
                    color: color,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ZoomableMediaSlide extends StatefulWidget {
  const _ZoomableMediaSlide({
    required this.item,
    required this.onSingleTap,
    required this.onZoomChanged,
  });

  final MediaViewerItem item;
  final VoidCallback onSingleTap;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomableMediaSlide> createState() => _ZoomableMediaSlideState();
}

class _ZoomableMediaSlideState extends State<_ZoomableMediaSlide>
    with SingleTickerProviderStateMixin {
  final TransformationController _controller = TransformationController();
  late final AnimationController _animController;
  Animation<Matrix4>? _matrixAnim;
  TapDownDetails? _doubleTapDetails;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(() {
        if (_matrixAnim != null) {
          _controller.value = _matrixAnim!.value;
        }
      });
    _controller.addListener(_handleMatrixChanged);
  }

  void _handleMatrixChanged() {
    final scale = _controller.value.getMaxScaleOnAxis();
    widget.onZoomChanged(scale > 1.05);
  }

  @override
  void dispose() {
    _controller.removeListener(_handleMatrixChanged);
    _controller.dispose();
    _animController.dispose();
    super.dispose();
  }

  void _handleDoubleTap() {
    final currentScale = _controller.value.getMaxScaleOnAxis();
    final target = Matrix4.identity();
    if (currentScale <= 1.05 && _doubleTapDetails != null) {
      final pos = _doubleTapDetails!.localPosition;
      const zoomScale = 2.5;
      target
        ..translateByDouble(
          -pos.dx * (zoomScale - 1),
          -pos.dy * (zoomScale - 1),
          0,
          1,
        )
        ..scaleByDouble(zoomScale, zoomScale, 1, 1);
    }

    _matrixAnim = Matrix4Tween(
      begin: _controller.value,
      end: target,
    ).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
    _animController.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final Widget imageWidget;
    if (item.file != null) {
      imageWidget = Image.file(
        item.file!,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => const _ViewerErrorPlaceholder(),
      );
    } else if (item.networkUrl != null && item.networkUrl!.trim().isNotEmpty) {
      imageWidget = TrashlyCachedImage(
        url: item.networkUrl!.trim(),
        fit: BoxFit.contain,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: CircularProgressIndicator(color: Colors.white),
          );
        },
        errorBuilder: (_, _, _) => const _ViewerErrorPlaceholder(),
      );
    } else {
      imageWidget = const _ViewerErrorPlaceholder();
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onSingleTap,
      onDoubleTapDown: (details) => _doubleTapDetails = details,
      onDoubleTap: _handleDoubleTap,
      child: InteractiveViewer(
        transformationController: _controller,
        minScale: 1.0,
        maxScale: 4.5,
        clipBehavior: Clip.none,
        child: Center(child: imageWidget),
      ),
    );
  }
}

class _ViewerErrorPlaceholder extends StatelessWidget {
  const _ViewerErrorPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(
          Icons.broken_image_outlined,
          size: 48,
          color: Colors.white.withValues(alpha: 0.65),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Unable to load media',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Colors.white.withValues(alpha: 0.75),
              ),
        ),
      ],
    );
  }
}
