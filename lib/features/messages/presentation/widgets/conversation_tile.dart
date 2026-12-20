import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_gender_tag.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../domain/models/messages_models.dart';

/// Stitch conversation row card for [MessagesScreen] with a Gmail-style
/// full-width expanding swipe-to-mark-read gesture, online dot, and unread dot.
class ConversationTile extends StatefulWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.onTap,
    this.onMarkAsRead,
  });

  final ChatConversation conversation;
  final VoidCallback onTap;
  final VoidCallback? onMarkAsRead;

  @override
  State<ConversationTile> createState() => _ConversationTileState();
}

class _ConversationTileState extends State<ConversationTile>
    with TickerProviderStateMixin {
  static const double _iconCenterFromRight = 32.0;
  static const double _flickVelocityThreshold = -650.0;
  static const double _flickMinDistance = 40.0;
  static const SpringDescription _snapSpring = SpringDescription(
    mass: 1.0,
    stiffness: 320.0,
    damping: 29.0,
  );

  late final AnimationController _springController;
  late final AnimationController _fillController;
  late final AnimationController _iconPopController;
  late final Animation<double> _fillAnimation;
  late final Animation<double> _iconPopAnimation;

  final ValueNotifier<double> _offsetNotifier = ValueNotifier<double>(0.0);
  double _rowWidth = 360.0;
  bool _isPressed = false;
  bool _isDragging = false;
  bool _isArmed = false;
  bool _commitFlashActive = false;

  double get _dragOffset => _offsetNotifier.value;
  double get _commitThreshold => (_rowWidth * 0.34).clamp(104.0, 148.0);

  @override
  void initState() {
    super.initState();
    _springController = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final next = _springController.value;
        _offsetNotifier.value = next;
        if (!_isDragging && _commitFlashActive && next.abs() < 1.0) {
          _commitFlashActive = false;
          _fillController.value = 0.0;
          if (mounted) setState(() {});
        }
      });

    _fillController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _fillAnimation = CurvedAnimation(
      parent: _fillController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );

    _iconPopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _iconPopAnimation = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.0, end: 1.26)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 45,
      ),
      TweenSequenceItem<double>(
        tween: Tween<double>(begin: 1.26, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 55,
      ),
    ]).animate(_iconPopController);
  }

  @override
  void dispose() {
    _springController.dispose();
    _fillController.dispose();
    _iconPopController.dispose();
    _offsetNotifier.dispose();
    super.dispose();
  }

  void _animateTo(double target, {double velocity = 0.0}) {
    final start = _dragOffset;
    if ((start - target).abs() < 0.5 && velocity.abs() < 20.0) {
      _springController.stop();
      _offsetNotifier.value = target;
      if (_commitFlashActive && target.abs() < 1.0) {
        _commitFlashActive = false;
        _fillController.value = 0.0;
        if (mounted) setState(() {});
      }
      return;
    }
    _springController.value = start;
    final simulation = SpringSimulation(_snapSpring, start, target, velocity);
    unawaited(_springController.animateWith(simulation).whenComplete(() {
      if (!mounted || _isDragging) return;
      if (_offsetNotifier.value.abs() < 1.5) {
        _offsetNotifier.value = 0.0;
        if (_commitFlashActive) {
          _commitFlashActive = false;
          _fillController.value = 0.0;
          setState(() {});
        }
      }
    }));
  }

  void _setArmed(bool armed, {required bool isUnread}) {
    if (_isArmed == armed) return;
    _isArmed = armed;
    if (armed) {
      unawaited(
        isUnread
            ? HapticFeedback.mediumImpact()
            : HapticFeedback.selectionClick(),
      );
      unawaited(_fillController.forward());
      unawaited(_iconPopController.forward(from: 0.0));
    } else {
      unawaited(_fillController.reverse());
    }
  }

  void _handleDragStart(DragStartDetails details) {
    if (widget.onMarkAsRead == null) return;
    _springController.stop();
    _isDragging = true;
    if (_commitFlashActive) {
      _commitFlashActive = false;
    }
    _isArmed = (-_dragOffset) >= _commitThreshold;
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (!_isDragging || widget.onMarkAsRead == null) return;
    final nextOffset = (_dragOffset + details.delta.dx).clamp(-_rowWidth, 0.0);
    _offsetNotifier.value = nextOffset;

    final armed = (-nextOffset) >= _commitThreshold;
    _setArmed(armed, isUnread: widget.conversation.unreadCount > 0);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (!_isDragging || widget.onMarkAsRead == null) return;
    _isDragging = false;
    final vx = details.primaryVelocity ?? 0.0;
    final hasUnread = widget.conversation.unreadCount > 0;
    final flickCommit =
        vx < _flickVelocityThreshold && (-_dragOffset) >= _flickMinDistance;
    final shouldCommit = _isArmed || flickCommit;

    if (shouldCommit && hasUnread) {
      if (!_isArmed) {
        _setArmed(true, isUnread: true);
      } else {
        unawaited(_fillController.forward());
        unawaited(_iconPopController.forward(from: 0.0));
      }
      _commitFlashActive = true;
      _isArmed = false;
      widget.onMarkAsRead?.call();
      _animateTo(0.0, velocity: vx.clamp(-500.0, 500.0));
      return;
    }

    _setArmed(false, isUnread: hasUnread);
    _animateTo(0.0, velocity: vx.clamp(-900.0, 900.0));
  }

  void _handleDragCancel() {
    if (!_isDragging) return;
    _isDragging = false;
    _setArmed(false, isUnread: widget.conversation.unreadCount > 0);
    _animateTo(0.0);
  }

  void _handleForegroundTap() {
    if (_isPressed) {
      setState(() => _isPressed = false);
    }
    if (_dragOffset < -8.0) {
      _setArmed(false, isUnread: widget.conversation.unreadCount > 0);
      _animateTo(0.0);
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final conversation = widget.conversation;
    final hasUnread = conversation.unreadCount > 0;
    final showUnreadAction = hasUnread || _commitFlashActive;
    final revealedIdentity = conversation.visibleRealIdentity;
    final lastMsg = conversation.lastMessage;
    final lastText = lastMsg?.text ?? 'No messages yet';
    final showInboxSeen =
        !hasUnread && conversation.isReadReceiptShown && (lastMsg?.isOutbound ?? false);
    final trailingMeta = showInboxSeen
        ? 'Seen · ${conversation.timeAgo}'
        : '· ${conversation.timeAgo}';

    final rowBg = isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final titleColor = isDark ? Colors.white : const Color(0xFF111827);
    final mutedColor = isDark ? AppColors.darkInkGray : const Color(0xFF6B7280);
    final brandCrimson =
        isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose;
    final dotColor = brandCrimson;
    final onlineColor = isDark ? AppColors.darkEmerald : AppColors.lightGreen;

    final trackBg =
        isDark ? const Color(0xFF1A1C22) : const Color(0xFFECEEF2);
    final trackFg =
        isDark ? const Color(0xFFD1D5DB) : const Color(0xFF374151);
    final filledBg = showUnreadAction
        ? brandCrimson
        : (isDark ? const Color(0xFF2B2E38) : const Color(0xFFDDE2EA));
    final filledFg = showUnreadAction ? Colors.white : trackFg;

    final foregroundContent = RepaintBoundary(
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          _LeftOnlyHorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                  _LeftOnlyHorizontalDragGestureRecognizer>(
            () => _LeftOnlyHorizontalDragGestureRecognizer(
              canAcceptRightDrag: () => _dragOffset < -1.0,
              debugOwner: this,
            ),
            (_LeftOnlyHorizontalDragGestureRecognizer instance) {
              instance
                ..onStart = _handleDragStart
                ..onUpdate = _handleDragUpdate
                ..onEnd = _handleDragEnd
                ..onCancel = _handleDragCancel;
            },
          ),
        },
        child: AnimatedScale(
          scale: _isPressed ? 0.985 : 1.0,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOutCubic,
          child: Material(
            color: rowBg,
            child: InkWell(
              onTapDown: (_) {
                if (!_isDragging && _dragOffset >= -8.0) {
                  setState(() => _isPressed = true);
                }
              },
              onTapCancel: () {
                if (_isPressed) setState(() => _isPressed = false);
              },
              onTap: _handleForegroundTap,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: 10,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      // 54dp Instagram DM Avatar + Online Green Dot
                      SizedBox(
                        width: 54,
                        height: 54,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            TrashlyAvatar(
                              imageUrl: conversation.imageUrl,
                              initials: conversation.initials,
                              emoji: conversation.emoji,
                              size: 54,
                              backgroundColor: isDark
                                  ? const Color(0xFF1F2028)
                                  : const Color(0xFFEFF2F7),
                              borderColor: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : const Color(0xFFE5E7EB),
                              semanticLabel: '${conversation.handle} avatar',
                            ),
                            if (conversation.isOnline)
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Semantics(
                                  label: 'Active now',
                                  child: TrashlyPulseDot(
                                    color: onlineColor,
                                    size: 14,
                                    ringBorderColor: rowBg,
                                    ringBorderWidth: 2.5,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      // Handle, Gender/Presence, Preview + TimeAgo & Unread Dot
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Flexible(
                                  child: Text(
                                    conversation.handle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: hasUnread
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: titleColor,
                                    ),
                                  ),
                                ),
                                if (conversation.hasGenderLabel) ...<Widget>[
                                  const SizedBox(width: 6),
                                  TrashlyGenderTag(
                                    label: conversation.genderLabel,
                                    symbol: conversation.genderSymbol,
                                    compact: true,
                                  ),
                                ],
                                if (conversation.isMuted) ...<Widget>[
                                  const SizedBox(width: 5),
                                  Icon(
                                    Icons.notifications_off_outlined,
                                    size: 14,
                                    color: mutedColor,
                                  ),
                                ],
                                if (revealedIdentity != null) ...<Widget>[
                                  const SizedBox(width: 5),
                                  Icon(
                                    Icons.verified_user_outlined,
                                    size: 14,
                                    color: brandCrimson,
                                  ),
                                ],
                              ],
                            ),
                            if (conversation.isOnline ||
                                (conversation.presenceLabel != null &&
                                    conversation.presenceLabel!
                                        .trim()
                                        .isNotEmpty)) ...<Widget>[
                              const SizedBox(height: 2),
                              Text(
                                conversation.isOnline
                                    ? 'Active now'
                                    : conversation.presenceLabel!.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: conversation.isOnline
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                  color: conversation.isOnline
                                      ? onlineColor
                                      : mutedColor,
                                ),
                              ),
                            ],
                            const SizedBox(height: 2),
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    revealedIdentity != null
                                        ? '$revealedIdentity · $lastText'
                                        : lastText,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: hasUnread
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: hasUnread
                                          ? titleColor
                                          : mutedColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  trailingMeta,
                                  style: AppTypography.tabular(
                                    TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: hasUnread
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: mutedColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (hasUnread) ...<Widget>[
                        const SizedBox(width: AppSpacing.sm),
                        Semantics(
                          label: 'Unread',
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: dotColor,
                              shape: BoxShape.circle,
                            ),
                          ),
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
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.hasBoundedWidth && constraints.maxWidth > 0) {
          _rowWidth = constraints.maxWidth;
        }
        return ClipRect(
          child: Stack(
            children: <Widget>[
              // Gmail-style full-width background with expanding circular fill.
              Positioned.fill(
                child: ValueListenableBuilder<double>(
                  valueListenable: _offsetNotifier,
                  builder: (context, offset, _) {
                    final revealedWidth = (-offset).clamp(0.0, double.infinity);
                    if (revealedWidth <= 0.5) {
                      return const SizedBox.shrink();
                    }
                    final progress =
                        (revealedWidth / _commitThreshold).clamp(0.0, 1.0);
                    final labelOpacity =
                        ((revealedWidth - 76.0) / 48.0).clamp(0.0, 1.0);

                    return AnimatedBuilder(
                      animation: Listenable.merge(<Listenable>[
                        _fillAnimation,
                        _iconPopAnimation,
                      ]),
                      builder: (context, _) {
                        final fillT = _fillAnimation.value;
                        final fgColor =
                            Color.lerp(trackFg, filledFg, fillT) ?? trackFg;
                        final iconScale = _iconPopAnimation.value *
                            (0.84 + 0.16 * Curves.easeOutCubic.transform(progress));

                        return ColoredBox(
                          color: trackBg,
                          child: CustomPaint(
                            painter: _CircularFillPainter(
                              progress: fillT,
                              color: filledBg,
                              centerOffsetFromRight: _iconCenterFromRight,
                            ),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Padding(
                                padding: const EdgeInsets.only(right: 21.0),
                                child: Semantics(
                                  label: showUnreadAction
                                      ? 'Mark as read'
                                      : 'Already read',
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (labelOpacity > 0.01)
                                        Opacity(
                                          opacity: labelOpacity,
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.only(right: 8),
                                            child: Text(
                                              showUnreadAction
                                                  ? 'Mark as read'
                                                  : 'Read',
                                              maxLines: 1,
                                              overflow: TextOverflow.fade,
                                              softWrap: false,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                                letterSpacing: 0.1,
                                                color: fgColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Transform.scale(
                                        scale: iconScale,
                                        child: Icon(
                                          showUnreadAction
                                              ? Icons.mark_chat_read_outlined
                                              : Icons.done_all_rounded,
                                          size: 22,
                                          color: fgColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              // Foreground row translated smoothly on its own GPU layer.
              ValueListenableBuilder<double>(
                valueListenable: _offsetNotifier,
                child: foregroundContent,
                builder: (context, offset, child) {
                  return Transform.translate(
                    offset: Offset(offset, 0),
                    child: child,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }
}

class _CircularFillPainter extends CustomPainter {
  const _CircularFillPainter({
    required this.progress,
    required this.color,
    required this.centerOffsetFromRight,
  });

  final double progress;
  final Color color;
  final double centerOffsetFromRight;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001) return;
    final center = Offset(size.width - centerOffsetFromRight, size.height / 2);
    final maxDx = math.max(center.dx, size.width - center.dx);
    final maxDy = size.height / 2;
    final maxRadius = math.sqrt(maxDx * maxDx + maxDy * maxDy) + 4.0;
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true;
    canvas.drawCircle(center, maxRadius * progress, paint);
  }

  @override
  bool shouldRepaint(_CircularFillPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.color != color ||
        oldDelegate.centerOffsetFromRight != centerOffsetFromRight;
  }
}

/// Accepts horizontal drags only when moving left (or returning right while
/// already open), immediately rejecting rightward drags on closed tiles so the
/// parent shell [PageView] can switch back to the previous tab seamlessly.
class _LeftOnlyHorizontalDragGestureRecognizer
    extends HorizontalDragGestureRecognizer {
  _LeftOnlyHorizontalDragGestureRecognizer({
    required this.canAcceptRightDrag,
    super.debugOwner,
  });

  final bool Function() canAcceptRightDrag;
  final Map<int, Offset> _startPositions = <int, Offset>{};
  final Set<int> _decidedPointers = <int>{};

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _startPositions[event.pointer] = event.position;
    _decidedPointers.remove(event.pointer);
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent &&
        !_decidedPointers.contains(event.pointer)) {
      final start = _startPositions[event.pointer];
      if (start != null) {
        final dx = event.position.dx - start.dx;
        final dy = event.position.dy - start.dy;
        if (dx.abs() >= 6.0 && dx.abs() > dy.abs()) {
          _decidedPointers.add(event.pointer);
          if (dx > 0 && !canAcceptRightDrag()) {
            _startPositions.remove(event.pointer);
            _decidedPointers.remove(event.pointer);
            resolve(GestureDisposition.rejected);
            stopTrackingPointer(event.pointer);
            return;
          }
        }
      }
    } else if (event is PointerUpEvent || event is PointerCancelEvent) {
      _startPositions.remove(event.pointer);
      _decidedPointers.remove(event.pointer);
    }
    super.handleEvent(event);
  }

  @override
  void didStopTrackingLastPointer(int pointer) {
    _startPositions.clear();
    _decidedPointers.clear();
    super.didStopTrackingLastPointer(pointer);
  }
}
