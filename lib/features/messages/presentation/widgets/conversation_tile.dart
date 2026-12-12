import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../domain/models/messages_models.dart';

/// Stitch conversation row card for [MessagesScreen] with horizontal swipe-to-reveal
/// `Mute` and `Delete` actions, online green dot, and unread dot.
class ConversationTile extends StatefulWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    required this.onTap,
    this.onToggleMute,
    this.onDelete,
  });

  final ChatConversation conversation;
  final VoidCallback onTap;
  final VoidCallback? onToggleMute;
  final VoidCallback? onDelete;

  @override
  State<ConversationTile> createState() => _ConversationTileState();
}

class _ConversationTileState extends State<ConversationTile>
    with SingleTickerProviderStateMixin {
  static const double _actionWidth = 64.0;
  static const double _maxRevealOffset = _actionWidth * 2; // 128dp

  late final AnimationController _snapController;
  Animation<double>? _snapAnimation;
  double _dragOffset = 0.0;

  @override
  void initState() {
    super.initState();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    )..addListener(() {
        if (_snapAnimation != null) {
          setState(() {
            _dragOffset = _snapAnimation!.value;
          });
        }
      });
  }

  @override
  void dispose() {
    _snapController.dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _snapAnimation = Tween<double>(begin: _dragOffset, end: target).animate(
      CurvedAnimation(parent: _snapController, curve: Curves.easeOut),
    );
    _snapController
      ..reset()
      ..forward();
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    if (widget.onToggleMute == null && widget.onDelete == null) return;
    _snapController.stop();
    final prevOffset = _dragOffset;
    final nextOffset =
        (_dragOffset + details.delta.dx).clamp(-_maxRevealOffset, 0.0);
    const threshold = -_maxRevealOffset * 0.4;
    if ((prevOffset >= threshold && nextOffset < threshold) ||
        (prevOffset < threshold && nextOffset >= threshold)) {
      unawaited(HapticFeedback.selectionClick());
    }
    setState(() {
      _dragOffset = nextOffset;
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    if (widget.onToggleMute == null && widget.onDelete == null) return;
    final vx = details.primaryVelocity ?? 0.0;
    if (vx < -280 || _dragOffset < -_maxRevealOffset * 0.4) {
      _animateTo(-_maxRevealOffset);
    } else {
      _animateTo(0.0);
    }
  }

  void _handleForegroundTap() {
    if (_dragOffset < -8.0) {
      _animateTo(0.0);
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.trashlyColors;
    final conversation = widget.conversation;
    final hasUnread = conversation.unreadCount > 0;
    final revealedIdentity = conversation.visibleRealIdentity;
    final lastText = conversation.lastMessage?.text ?? 'No messages yet';

    final cardBg = isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    final trackBg =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final titleColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final accentColor =
        isDark ? const Color(0xFFFB7185) : AppColors.lightBlueAccent;
    final dotColor = isDark ? AppColors.darkRose : AppColors.lightBlueAccent;
    final onlineColor = isDark ? AppColors.darkEmerald : AppColors.lightGreen;

    final muteBg = isDark ? const Color(0xFF4B5563) : AppColors.lightInkMuted;
    final deleteBg = isDark ? AppColors.darkRose : AppColors.lightDanger;

    return Container(
      decoration: BoxDecoration(
        color: trackBg,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: <Widget>[
          // Underlying Swipe Action Buttons (Mute & Delete)
          Positioned.fill(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _SwipeActionButton(
                  width: _actionWidth,
                  color: muteBg,
                  icon: conversation.isMuted
                      ? Icons.notifications_active_outlined
                      : Icons.notifications_off_outlined,
                  label: conversation.isMuted ? 'Unmute' : 'Mute',
                  onTap: () {
                    _animateTo(0.0);
                    widget.onToggleMute?.call();
                  },
                ),
                _SwipeActionButton(
                  width: _actionWidth,
                  color: deleteBg,
                  icon: Icons.delete_outline,
                  label: 'Delete',
                  onTap: () {
                    _animateTo(0.0);
                    widget.onDelete?.call();
                  },
                ),
              ],
            ),
          ),
          // Foreground Slidable Card Content
          Transform.translate(
            offset: Offset(_dragOffset, 0),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragUpdate: _handleDragUpdate,
              onHorizontalDragEnd: _handleDragEnd,
              child: Material(
                color: cardBg,
                child: InkWell(
                  onTap: _handleForegroundTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          // Avatar + Online Green Dot
                          SizedBox(
                            width: 48,
                            height: 48,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: <Widget>[
                                TrashlyAvatar(
                                  imageUrl: conversation.imageUrl,
                                  initials: conversation.initials,
                                  emoji: conversation.emoji,
                                  size: 48,
                                  backgroundColor: isDark
                                      ? AppColors.darkSurfaceElevated
                                      : AppColors.lightBlueSoft,
                                  borderColor: isDark
                                      ? Colors.white.withValues(alpha: 0.08)
                                      : AppColors.lightBorder,
                                  semanticLabel:
                                      '${conversation.handle} avatar',
                                ),
                                if (conversation.isVerified ||
                                    !conversation.isExpiring)
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color: onlineColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: cardBg,
                                          width: 2,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          // Handle, Timestamp, Preview & Unread Dot
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Expanded(
                                      child: Row(
                                        children: <Widget>[
                                          Flexible(
                                            child: Text(
                                              conversation.handle,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 14.5,
                                                fontWeight: FontWeight.w600,
                                                color: titleColor,
                                              ),
                                            ),
                                          ),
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
                                              color: colors.accentBlue,
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    Text(
                                      conversation.timeAgo,
                                      style: AppTypography.tabular(
                                        TextStyle(
                                          fontSize: 12,
                                          fontWeight: hasUnread
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: hasUnread
                                              ? accentColor
                                              : mutedColor,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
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
                                    if (hasUnread) ...<Widget>[
                                      const SizedBox(width: AppSpacing.xs),
                                      Semantics(
                                        label: 'Unread',
                                        child: Container(
                                          width: 10,
                                          height: 10,
                                          decoration: BoxDecoration(
                                            color: dotColor,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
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
        ],
      ),
    );
  }
}

class _SwipeActionButton extends StatelessWidget {
  const _SwipeActionButton({
    required this.width,
    required this.color,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final double width;
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: color,
        child: InkWell(
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            onTap();
          },
          child: SizedBox(
            width: width,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 19, color: Colors.white),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
