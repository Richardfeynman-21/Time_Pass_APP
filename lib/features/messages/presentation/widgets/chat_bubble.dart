import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_media_viewer.dart';
import '../../domain/models/messages_models.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

enum _SwipeAxisMode {
  none,
  replyRight,
  timelineLeft,
}

/// Instagram DM-styled chat bubble in Trashly's crimson/obsidian palette,
/// with grouped pill radii, tactile press scale, quoted reply header,
/// double-tap heart burst, swipe-right to reply, synchronized swipe-left
/// timeline reveal, voice note playback, and long-press reaction menu.
class ChatBubble extends StatefulWidget {
  const ChatBubble({
    super.key,
    required this.message,
    this.peerHandle,
    this.avatarImageUrl,
    this.avatarInitials,
    this.avatarEmoji,
    this.showPeerAvatar = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.reactionEmoji,
    this.showSeenReceipt = false,
    this.onLongPress,
    this.onDoubleTapHeart,
    this.onSwipeReply,
    this.onTapReplyPreview,
    this.timelineRevealProgress = 0.0,
    this.onTimelineDragUpdate,
    this.onTimelineDragEnd,
    this.isHighlighted = false,
    this.isAudioPlaying = false,
    this.audioProgress = 0.0,
    this.onToggleAudio,
  });

  final ChatMessage message;
  final String? peerHandle;
  final String? avatarImageUrl;
  final String? avatarInitials;
  final String? avatarEmoji;
  final bool showPeerAvatar;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final String? reactionEmoji;
  final bool showSeenReceipt;
  final VoidCallback? onLongPress;
  final VoidCallback? onDoubleTapHeart;
  final VoidCallback? onSwipeReply;
  final VoidCallback? onTapReplyPreview;

  /// `0.0..1.0` progress for synchronized swipe-left timestamp timeline reveal.
  final double timelineRevealProgress;
  final ValueChanged<double>? onTimelineDragUpdate;
  final ValueChanged<double>? onTimelineDragEnd;
  final bool isHighlighted;

  final bool isAudioPlaying;
  final double audioProgress;
  final VoidCallback? onToggleAudio;

  @override
  State<ChatBubble> createState() => _ChatBubbleState();
}

class _ChatBubbleState extends State<ChatBubble>
    with TickerProviderStateMixin {
  static const double _replyTriggerThreshold = 42.0;
  static const double _replyMaxDrag = 68.0;
  static const double _timelineSlideDistance = 64.0;

  late final AnimationController _snapController;
  late final AnimationController _heartPopController;
  Animation<double>? _snapAnimation;

  double _replyDragOffset = 0.0;
  bool _didTriggerReplyHaptic = false;
  bool _isPressed = false;
  _SwipeAxisMode _swipeMode = _SwipeAxisMode.none;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        if (_snapAnimation != null) {
          setState(() {
            _replyDragOffset = _snapAnimation!.value;
          });
        }
      });
    _heartPopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );
  }

  @override
  void dispose() {
    _snapController.dispose();
    _heartPopController.dispose();
    super.dispose();
  }

  void _animateReplyOffsetBack() {
    if (_replyDragOffset == 0.0) return;
    _snapAnimation = Tween<double>(begin: _replyDragOffset, end: 0.0).animate(
      CurvedAnimation(parent: _snapController, curve: Curves.easeOutBack),
    );
    _snapController
      ..reset()
      ..forward();
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    _snapController.stop();
    if (_isPressed) setState(() => _isPressed = false);
    _swipeMode = _SwipeAxisMode.none;
    _didTriggerReplyHaptic = false;
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    final dx = details.delta.dx;
    if (_swipeMode == _SwipeAxisMode.none) {
      if ((widget.timelineRevealProgress > 0.01 || dx < -0.8) &&
          widget.onTimelineDragUpdate != null) {
        _swipeMode = _SwipeAxisMode.timelineLeft;
      } else if (dx > 0.8 && widget.onSwipeReply != null) {
        _swipeMode = _SwipeAxisMode.replyRight;
      }
    }

    if (_swipeMode == _SwipeAxisMode.timelineLeft) {
      widget.onTimelineDragUpdate?.call(dx);
      return;
    }

    if (_swipeMode == _SwipeAxisMode.replyRight) {
      final resistance = _replyDragOffset > _replyTriggerThreshold ? 0.40 : 1.0;
      final next = (_replyDragOffset + dx * resistance).clamp(0.0, _replyMaxDrag);
      if (!_didTriggerReplyHaptic && next >= _replyTriggerThreshold) {
        _didTriggerReplyHaptic = true;
        unawaited(HapticFeedback.mediumImpact());
      }
      setState(() {
        _replyDragOffset = next;
      });
    }
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    final vx = details.primaryVelocity ?? 0.0;
    if (_swipeMode == _SwipeAxisMode.timelineLeft) {
      widget.onTimelineDragEnd?.call(vx);
    } else if (_swipeMode == _SwipeAxisMode.replyRight) {
      if (_replyDragOffset >= _replyTriggerThreshold || vx > 380) {
        if (!_didTriggerReplyHaptic) {
          unawaited(HapticFeedback.mediumImpact());
        }
        widget.onSwipeReply?.call();
      }
      _animateReplyOffsetBack();
    }
    _swipeMode = _SwipeAxisMode.none;
    _didTriggerReplyHaptic = false;
  }

  void _handleHorizontalDragCancel() {
    if (_swipeMode == _SwipeAxisMode.timelineLeft) {
      widget.onTimelineDragEnd?.call(0.0);
    }
    _animateReplyOffsetBack();
    _swipeMode = _SwipeAxisMode.none;
    _didTriggerReplyHaptic = false;
  }

  void _handleDoubleTap() {
    if (widget.onDoubleTapHeart == null) return;
    unawaited(HapticFeedback.lightImpact());
    _heartPopController.forward(from: 0.0);
    widget.onDoubleTapHeart?.call();
  }

  String _formatReplyHeaderLabel(ChatMessage msg) {
    final targetSender = msg.replyToSenderLabel?.trim() ?? '';
    final peer = widget.peerHandle?.trim().isNotEmpty == true
        ? widget.peerHandle!.trim()
        : (msg.senderLabel.isNotEmpty ? msg.senderLabel : 'peer');
    if (msg.isOutbound) {
      if (targetSender.toLowerCase() == 'yourself' ||
          targetSender.toLowerCase() == 'you') {
        return 'You replied to yourself';
      }
      if (targetSender.isNotEmpty) {
        return 'You replied to $targetSender';
      }
      return 'You replied to $peer';
    }
    if (targetSender.toLowerCase() == 'you' ||
        targetSender.toLowerCase() == 'yourself') {
      return '$peer replied to you';
    }
    if (targetSender.isNotEmpty) {
      return '$peer replied to $targetSender';
    }
    return '$peer replied';
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.message;
    if (message.isSystemNotice) {
      return const SizedBox.shrink();
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.74;
    final isOutbound = message.isOutbound;
    final timelineT = widget.timelineRevealProgress.clamp(0.0, 1.0);

    // Signature Trashly Crimson/Red sender bubbles + dark obsidian / soft neutral received bubbles
    final outboundGradient = isDark
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFFF3B5C),
              Color(0xFFE11D48),
              Color(0xFFBE123C),
            ],
          )
        : const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              Color(0xFFF43F5E),
              Color(0xFFE11D48),
              Color(0xFFC8102E),
            ],
          );

    final receivedBg =
        isDark ? const Color(0xFF1C1C21) : const Color(0xFFEFEFEF);
    final receivedBorder = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);
    final receivedInk = isDark ? Colors.white : const Color(0xFF111827);
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final reactionBorder =
        isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final reactionBg =
        isDark ? const Color(0xFF222228) : AppColors.lightSurface;
    final replyAccent =
        isDark ? const Color(0xFFFF4D6D) : AppColors.lightRose;
    final replyPillBg =
        isDark ? const Color(0xFF141418) : const Color(0xFFF3F4F6);

    const double outerR = 22.0;
    const double innerR = 5.0;

    final borderRadius = BorderRadius.only(
      topLeft: Radius.circular(
        !isOutbound && !widget.isFirstInGroup ? innerR : outerR,
      ),
      bottomLeft: Radius.circular(
        !isOutbound && !widget.isLastInGroup ? innerR : outerR,
      ),
      topRight: Radius.circular(
        isOutbound && !widget.isFirstInGroup ? innerR : outerR,
      ),
      bottomRight: Radius.circular(
        isOutbound && !widget.isLastInGroup ? innerR : outerR,
      ),
    );

    final Widget bubble = GestureDetector(
      onTapDown: (_) {
        if (widget.onLongPress != null || widget.onDoubleTapHeart != null) {
          setState(() => _isPressed = true);
        }
      },
      onTapUp: (_) {
        if (_isPressed) setState(() => _isPressed = false);
      },
      onTapCancel: () {
        if (_isPressed) setState(() => _isPressed = false);
      },
      onLongPressStart: (_) {
        if (!_isPressed) setState(() => _isPressed = true);
      },
      onLongPressEnd: (_) {
        if (_isPressed) setState(() => _isPressed = false);
      },
      onLongPress: () {
        if (_isPressed) setState(() => _isPressed = false);
        widget.onLongPress?.call();
      },
      onDoubleTap:
          (widget.onDoubleTapHeart != null && !message.hasAudio)
              ? _handleDoubleTap
              : null,
      child: AnimatedScale(
        scale: _isPressed ? 0.96 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              decoration: BoxDecoration(
                gradient: isOutbound ? outboundGradient : null,
                color: isOutbound ? null : receivedBg,
                borderRadius: borderRadius,
                border: widget.isHighlighted
                    ? Border.all(
                        color: isDark ? Colors.white70 : replyAccent,
                        width: 1.5,
                      )
                    : (isOutbound
                        ? null
                        : Border.all(color: receivedBorder, width: 0.5)),
                boxShadow: isOutbound && !isDark
                    ? <BoxShadow>[
                        BoxShadow(
                          color: const Color(0xFFE11D48).withValues(alpha: 0.16),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ]
                    : null,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (message.mediaUrl != null &&
                      message.mediaUrl!.trim().isNotEmpty) ...<Widget>[
                    GestureDetector(
                      onTap: () => unawaited(
                        showTrashlyMediaViewer(
                          context,
                          items: <MediaViewerItem>[
                            MediaViewerItem.network(message.mediaUrl!.trim()),
                          ],
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: AppRadius.mdAll,
                        child: Image.network(
                          message.mediaUrl!,
                          width: maxBubbleWidth - 28,
                          height: 170,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            size: 28,
                          ),
                        ),
                      ),
                    ),
                    if (message.text.trim().isNotEmpty)
                      const SizedBox(height: 6),
                  ],
                  if (message.hasAudio) ...<Widget>[
                    _ChatVoiceNotePlayer(
                      durationLabel: message.audioDurationLabel ?? '0:05',
                      isOutbound: isOutbound,
                      inkColor: isOutbound ? Colors.white : receivedInk,
                      isPlaying: widget.isAudioPlaying,
                      progress: widget.audioProgress,
                      onTogglePlay: widget.onToggleAudio,
                    ),
                    if (message.text.trim().isNotEmpty)
                      const SizedBox(height: 6),
                  ],
                  if (message.text.trim().isNotEmpty)
                    Text(
                      message.text,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.35,
                        letterSpacing: -0.1,
                        color: isOutbound ? Colors.white : receivedInk,
                      ),
                    ),
                ],
              ),
            ),
            // Animated overlapping Instagram reaction pill
            if (widget.reactionEmoji != null)
              Positioned(
                right: isOutbound ? null : 8,
                left: isOutbound ? 8 : null,
                bottom: -11,
                child: TweenAnimationBuilder<double>(
                  key: ValueKey<String>(widget.reactionEmoji!),
                  tween: Tween<double>(begin: 0.4, end: 1.0),
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) => Transform.scale(
                    scale: scale,
                    child: child,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: reactionBg,
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(color: reactionBorder, width: 2),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x1A000000),
                          blurRadius: 4,
                          offset: Offset(0, 1),
                        ),
                      ],
                    ),
                    child: Text(
                      widget.reactionEmoji!,
                      style: const TextStyle(fontSize: 12, height: 1.1),
                    ),
                  ),
                ),
              ),
            // Playful double-tap heart burst spell
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _heartPopController,
                  builder: (context, _) {
                    if (_heartPopController.isDismissed ||
                        _heartPopController.isCompleted) {
                      return const SizedBox.shrink();
                    }
                    final t = _heartPopController.value;
                    final scale = t < 0.40
                        ? Curves.easeOutBack.transform(t / 0.40) * 1.35
                        : (1.35 - 0.45 * ((t - 0.40) / 0.60));
                    final tilt = t < 0.35
                        ? -0.14 * (t / 0.35)
                        : -0.14 * (1.0 - (t - 0.35) / 0.65);
                    final opacity =
                        t < 0.65 ? 1.0 : (1.0 - (t - 0.65) / 0.35);
                    return Center(
                      child: Opacity(
                        opacity: opacity.clamp(0.0, 1.0),
                        child: Transform.rotate(
                          angle: tilt,
                          child: Transform.scale(
                            scale: scale.clamp(0.0, 1.6),
                            child: const Text(
                              '❤️',
                              style: TextStyle(fontSize: 30),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final hasReplyContext = message.replyPreviewText != null &&
        message.replyPreviewText!.trim().isNotEmpty;

    final Widget? replyQuoteBlock = hasReplyContext
        ? GestureDetector(
            onTap: widget.onTapReplyPreview,
            child: Column(
              crossAxisAlignment: isOutbound
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.reply_rounded,
                        size: 12,
                        color: mutedColor,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          _formatReplyHeaderLabel(message),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: mutedColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  constraints: BoxConstraints(maxWidth: maxBubbleWidth * 0.88),
                  margin: const EdgeInsets.only(bottom: 4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: replyPillBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : Colors.black.withValues(alpha: 0.05),
                      width: 0.5,
                    ),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 3,
                          decoration: BoxDecoration(
                            color: replyAccent,
                            borderRadius: AppRadius.fullAll,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            message.replyPreviewText!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.3,
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.78)
                                  : const Color(0xFF4B5563),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          )
        : null;

    final double bottomExtra = widget.reactionEmoji != null ? 11 : 0;

    final Widget bubbleContent = isOutbound
        ? Padding(
            padding: EdgeInsets.only(bottom: bottomExtra),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                ?replyQuoteBlock,
                Align(
                  alignment: Alignment.centerRight,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Flexible(
                        child: AnimatedOpacity(
                          opacity: message.isSending ? 0.84 : 1.0,
                          duration: const Duration(milliseconds: 160),
                          child: bubble,
                        ),
                      ),
                      if (message.isSending)
                        Padding(
                          padding: const EdgeInsets.only(left: 6, bottom: 2),
                          child: _InstagramSendingIndicator(isDark: isDark),
                        ),
                    ],
                  ),
                ),
                if (message.isSending) ...<Widget>[
                  const SizedBox(height: 3),
                  Padding(
                    padding: const EdgeInsets.only(right: 24),
                    child: Text(
                      'Sending...',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                  ),
                ] else if (widget.showSeenReceipt) ...<Widget>[
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xxs),
                    child: Text(
                      'Seen',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          )
        : Padding(
            padding: EdgeInsets.only(bottom: bottomExtra),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                if (widget.showPeerAvatar)
                  Padding(
                    padding:
                        const EdgeInsets.only(right: AppSpacing.xs, bottom: 2),
                    child: TrashlyAvatar(
                      imageUrl: widget.avatarImageUrl,
                      initials: widget.avatarInitials,
                      emoji: widget.avatarEmoji,
                      size: 28,
                      backgroundColor: isDark
                          ? AppColors.darkSurfaceElevated
                          : AppColors.lightRedTint,
                      borderColor: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : AppColors.lightBorder,
                      semanticLabel: '${message.senderLabel} avatar',
                    ),
                  )
                else
                  const SizedBox(width: 36),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ?replyQuoteBlock,
                      bubble,
                    ],
                  ),
                ),
              ],
            ),
          );

    final replyProgress =
        (_replyDragOffset / _replyTriggerThreshold).clamp(0.0, 1.0);
    final isReplyReady = _replyDragOffset >= _replyTriggerThreshold;
    final horizontalShift =
        _replyDragOffset - (timelineT * _timelineSlideDistance);

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragStart: (widget.onSwipeReply != null ||
              widget.onTimelineDragUpdate != null)
          ? _handleHorizontalDragStart
          : null,
      onHorizontalDragUpdate: (widget.onSwipeReply != null ||
              widget.onTimelineDragUpdate != null)
          ? _handleHorizontalDragUpdate
          : null,
      onHorizontalDragEnd: (widget.onSwipeReply != null ||
              widget.onTimelineDragUpdate != null)
          ? _handleHorizontalDragEnd
          : null,
      onHorizontalDragCancel: (widget.onSwipeReply != null ||
              widget.onTimelineDragUpdate != null)
          ? _handleHorizontalDragCancel
          : null,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          // Left swipe-right-to-reply icon indicator with spring pulse at threshold
          if (_replyDragOffset > 2.0)
            Positioned(
              left: 4,
              child: Opacity(
                opacity: replyProgress,
                child: AnimatedScale(
                  scale: isReplyReady ? 1.12 : (0.65 + (0.35 * replyProgress)),
                  duration: const Duration(milliseconds: 140),
                  curve: Curves.easeOutBack,
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: isReplyReady
                          ? replyAccent
                          : (isDark
                              ? const Color(0xFF26262A)
                              : const Color(0xFFE5E7EB)),
                      shape: BoxShape.circle,
                      boxShadow: isReplyReady
                          ? <BoxShadow>[
                              BoxShadow(
                                color: replyAccent.withValues(alpha: 0.32),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Icon(
                      Icons.reply_rounded,
                      size: 18,
                      color: isReplyReady ? Colors.white : mutedColor,
                    ),
                  ),
                ),
              ),
            ),
          // Right swipe-left timeline timestamp reveal
          if (timelineT > 0.005)
            Positioned(
              right: 0,
              child: Opacity(
                opacity: timelineT,
                child: Transform.translate(
                  offset: Offset((1.0 - timelineT) * 18.0, 0),
                  child: SizedBox(
                    width: _timelineSlideDistance - 6,
                    child: Text(
                      message.timestampLabel,
                      textAlign: TextAlign.right,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: mutedColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // Foreground shifted bubble row
          Transform.translate(
            offset: Offset(horizontalShift, 0),
            child: bubbleContent,
          ),
        ],
      ),
    );
  }
}

class _ChatVoiceNotePlayer extends StatelessWidget {
  const _ChatVoiceNotePlayer({
    required this.durationLabel,
    required this.isOutbound,
    required this.inkColor,
    required this.isPlaying,
    required this.progress,
    this.onTogglePlay,
  });

  final String durationLabel;
  final bool isOutbound;
  final Color inkColor;
  final bool isPlaying;
  final double progress;
  final VoidCallback? onTogglePlay;

  @override
  Widget build(BuildContext context) {
    final pillColor = isOutbound
        ? Colors.white.withValues(alpha: 0.22)
        : inkColor.withValues(alpha: 0.12);
    final trackColor = isOutbound
        ? Colors.white.withValues(alpha: 0.28)
        : inkColor.withValues(alpha: 0.18);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TrashlyIconButton(
          icon: isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
          semanticLabel: isPlaying ? 'Pause voice note' : 'Play voice note',
          visualSize: 38,
          iconSize: 22,
          backgroundColor: pillColor,
          iconColor: inkColor,
          onPressed: onTogglePlay,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.graphic_eq, size: 15, color: inkColor),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      isPlaying
                          ? 'Playing · $durationLabel'
                          : 'Voice note ($durationLabel)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: inkColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: 120,
                height: 3,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: isPlaying ? progress.clamp(0.0, 1.0) : 0.0,
                    backgroundColor: trackColor,
                    valueColor: AlwaysStoppedAnimation<Color>(inkColor),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Instagram DM-style circular hollow sending glyph + paper-plane icon shown
/// beside outbound messages while delivery is in flight.
class _InstagramSendingIndicator extends StatefulWidget {
  const _InstagramSendingIndicator({required this.isDark});

  final bool isDark;

  @override
  State<_InstagramSendingIndicator> createState() =>
      _InstagramSendingIndicatorState();
}

class _InstagramSendingIndicatorState extends State<_InstagramSendingIndicator>
    with SingleTickerProviderStateMixin {
  AnimationController? _spinController;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _spinController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 950),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _spinController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ringColor = widget.isDark
        ? const Color(0xFFFF3B5C).withValues(alpha: 0.78)
        : AppColors.lightRose.withValues(alpha: 0.85);
    final trackColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.black.withValues(alpha: 0.10);

    final glyph = SizedBox(
      key: const ValueKey<String>('chat_bubble_sending_icon'),
      width: 16,
      height: 16,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          if (_spinController != null)
            AnimatedBuilder(
              animation: _spinController!,
              builder: (context, _) {
                return Transform.rotate(
                  angle: _spinController!.value * 2 * math.pi,
                  child: CustomPaint(
                    size: const Size.square(16),
                    painter: _SendingArcPainter(
                      ringColor: ringColor,
                      trackColor: trackColor,
                    ),
                  ),
                );
              },
            )
          else
            CustomPaint(
              size: const Size.square(16),
              painter: _SendingArcPainter(
                ringColor: ringColor,
                trackColor: trackColor,
              ),
            ),
          Icon(
            Icons.near_me_outlined,
            size: 9.5,
            color: ringColor,
          ),
        ],
      ),
    );

    return Semantics(
      label: 'Sending',
      child: glyph,
    );
  }
}

class _SendingArcPainter extends CustomPainter {
  const _SendingArcPainter({
    required this.ringColor,
    required this.trackColor,
  });

  final Color ringColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 1.5) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      math.pi * 1.15,
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _SendingArcPainter oldDelegate) {
    return oldDelegate.ringColor != ringColor ||
        oldDelegate.trackColor != trackColor;
  }
}
