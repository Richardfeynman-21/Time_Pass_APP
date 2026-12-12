import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../domain/models/thread_models.dart';

/// Nested comment card replicating Stitch `02` (Light) & `43` (Dark).
class ThreadCommentTile extends StatelessWidget {
  const ThreadCommentTile({
    super.key,
    required this.comment,
    required this.onUpvoteComment,
    required this.onReplyToComment,
    this.depth = 0,
  });

  final ThreadComment comment;
  final ValueChanged<String> onUpvoteComment;
  final void Function(String commentId, String handle) onReplyToComment;
  final int depth;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isNested = depth > 0;

    final avatarBg = isDark
        ? const Color(0xFF222328)
        : AppColors.lightSurfaceContainerHigh;
    final nestedBg = isDark
        ? const Color(0xFF16171A)
        : AppColors.lightSurfaceContainerLow;

    final Widget commentContent = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (!isNested) ...<Widget>[
              TrashlyAvatar(
                initials: _initialsFromHandle(comment.authorHandle),
                size: 28,
                backgroundColor: avatarBg,
                borderColor: colors.border,
                semanticLabel: '${comment.authorHandle} avatar',
              ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (isNested)
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkRose
                                      : AppColors.lightInkPrimary,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            Text(
                              comment.authorHandle,
                              style: textTheme.labelLarge?.copyWith(
                                color: colors.inkPrimary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (comment.isOp)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: avatarBg,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'OP',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: colors.inkMuted,
                                  ),
                                ),
                              ),
                            Text(
                              comment.authorMeta != null
                                  ? '· ${comment.authorMeta}'
                                  : '· ${comment.timeAgo}',
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (comment.badgeLabel != null) ...<Widget>[
                        const SizedBox(width: AppSpacing.xs),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (comment.badgeLabel!
                                .toLowerCase()
                                .contains('verified')) ...<Widget>[
                              Icon(
                                Icons.verified,
                                size: 12,
                                color: colors.accentBlue,
                              ),
                              const SizedBox(width: 2),
                            ],
                            Text(
                              comment.badgeLabel!,
                              style: textTheme.labelSmall?.copyWith(
                                color: comment.badgeLabel!
                                        .toLowerCase()
                                        .contains('verified')
                                    ? colors.accentBlue
                                    : colors.inkMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    comment.body,
                    style: textTheme.bodySmall?.copyWith(
                      color: isNested ? colors.inkMuted : colors.inkPrimary,
                      fontSize: 13.5,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      _CommentActionButton(
                        key: ValueKey<String>('comment_upvote_${comment.id}'),
                        semanticLabel:
                            'Upvote comment by ${comment.authorHandle}',
                        icon: Icons.north,
                        label: '${comment.score}',
                        isActive: comment.isUpvoted,
                        onPressed: () => onUpvoteComment(comment.id),
                      ),
                      _CommentActionButton(
                        key: ValueKey<String>('comment_reply_${comment.id}'),
                        semanticLabel: 'Reply to ${comment.authorHandle}',
                        icon: Icons.reply,
                        label: 'Reply',
                        isActive: false,
                        onPressed: () => onReplyToComment(
                          comment.id,
                          comment.authorHandle,
                        ),
                      ),
                    ],
                  ),
                  if (comment.replies.isNotEmpty) ...<Widget>[
                    const SizedBox(height: AppSpacing.xs),
                    for (var i = 0; i < comment.replies.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(height: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        decoration: BoxDecoration(
                          color: nestedBg,
                          borderRadius: AppRadius.mdAll,
                        ),
                        child: ThreadCommentTile(
                          comment: comment.replies[i],
                          onUpvoteComment: onUpvoteComment,
                          onReplyToComment: onReplyToComment,
                          depth: depth + 1,
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ),
      ],
    );

    if (isNested) {
      return commentContent;
    }

    return TrashlyCard(
      borderRadius: AppRadius.input,
      backgroundColor: colors.cardSurface,
      borderColor: isDark ? colors.border : AppColors.lightBorderCard,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: commentContent,
    );
  }

  static String _initialsFromHandle(String handle) {
    final cleaned = handle.replaceFirst('@', '').trim();
    if (cleaned.isEmpty) return 'U';
    final parts = cleaned.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final first = String.fromCharCodes(parts[0].runes.take(1));
      final second = String.fromCharCodes(parts[1].runes.take(1));
      return '$first$second'.toUpperCase();
    }
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }
}

class _CommentActionButton extends StatelessWidget {
  const _CommentActionButton({
    super.key,
    required this.semanticLabel,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onPressed,
  });

  final String semanticLabel;
  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final activeColor = isDark ? AppColors.darkRose : colors.primaryAction;
    final fg = isActive ? activeColor : colors.inkMuted;

    void handleTap() {
      unawaited(HapticFeedback.selectionClick());
      onPressed();
    }

    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        elevation: 0,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: handleTap,
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 14, color: fg),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: AppTypography.tabular(
                        textTheme.labelSmall ??
                            const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                      ).copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
