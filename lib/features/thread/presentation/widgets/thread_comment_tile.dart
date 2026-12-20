import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_gender_tag.dart';
import '../../domain/models/thread_models.dart';

/// X-style connected thread comment row with vertical thread spine and zero nested boxes.
class ThreadCommentTile extends StatelessWidget {
  const ThreadCommentTile({
    super.key,
    required this.comment,
    required this.onUpvoteComment,
    required this.onReplyToComment,
    this.depth = 0,
    this.hasNextSibling = false,
  });

  final ThreadComment comment;
  final ValueChanged<String> onUpvoteComment;
  final void Function(String commentId, String handle) onReplyToComment;
  final int depth;
  final bool hasNextSibling;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final hasReplies = comment.replies.isNotEmpty;
    final showDownConnector = hasReplies || hasNextSibling;
    final avatarSize = depth == 0 ? 34.0 : 28.0;

    final avatarBg = isDark
        ? const Color(0xFF222328)
        : AppColors.lightSurfaceContainerHigh;
    final threadLineColor = isDark
        ? const Color(0xFF2E3038)
        : AppColors.lightBorderCard;

    final Widget commentRow = Padding(
      padding: EdgeInsets.fromLTRB(
        depth == 0 ? AppSpacing.md : 0,
        depth == 0 ? 10 : 4,
        depth == 0 ? AppSpacing.xs : 0,
        0,
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Avatar + X Vertical Thread Spine
            SizedBox(
              width: 34,
              child: Column(
                children: <Widget>[
                  TrashlyAvatar(
                    imageUrl: comment.authorAvatarUrl,
                    assetPath: TrashlyAnonAvatars.assetForPost(
                      itemId: 'comment:${comment.id}',
                      authorHandle: comment.authorHandle,
                    ),
                    emoji: comment.authorAvatarEmoji,
                    initials: _initialsFromHandle(comment.authorHandle),
                    size: avatarSize,
                    backgroundColor: avatarBg,
                    borderColor: colors.border,
                    semanticLabel: '${comment.authorHandle} avatar',
                  ),
                  if (showDownConnector)
                    Expanded(
                      child: Center(
                        child: Container(
                          width: 2,
                          margin: const EdgeInsets.only(top: 4),
                          color: threadLineColor,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: hasReplies ? 6 : 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    // Author & Badge Row
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Expanded(
                          child: Wrap(
                            spacing: 5,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                comment.authorHandle,
                                style: textTheme.labelLarge?.copyWith(
                                  color: colors.inkPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (TrashlyGenderTag.isDisplayable(
                                  comment.genderLabel))
                                TrashlyGenderTag(
                                  label: comment.genderLabel,
                                  compact: true,
                                ),
                              if (comment.isOp)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 1,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkRose
                                            .withValues(alpha: 0.18)
                                        : AppColors.lightBlueSoft,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    'OP',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.darkRose
                                          : AppColors.lightBlueAccent,
                                    ),
                                  ),
                                ),
                              Text(
                                comment.authorMeta != null
                                    ? '· ${comment.authorMeta}'
                                    : '· ${comment.timeAgo}',
                                style: textTheme.labelSmall?.copyWith(
                                  color: colors.inkMuted,
                                  fontSize: 12,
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
                                  size: 13,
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

                    const SizedBox(height: 3),

                    // Comment Body
                    Padding(
                      padding: const EdgeInsets.only(right: AppSpacing.xs),
                      child: Text(
                        comment.body,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontSize: 14,
                          height: 1.38,
                        ),
                      ),
                    ),

                    // Compact Action Row (48x48dp hitboxes)
                    Wrap(
                      spacing: AppSpacing.xs,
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
                          icon: Icons.chat_bubble_outline,
                          label: 'Reply',
                          isActive: false,
                          onPressed: () => onReplyToComment(
                            comment.id,
                            comment.authorHandle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    if (!hasReplies) {
      return commentRow;
    }

    // Flatten nested replies past depth 1 horizontally so text never gets squished
    return ColoredBox(
      color: colors.canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          commentRow,
          for (var i = 0; i < comment.replies.length; i++)
            Padding(
              padding: EdgeInsets.only(
                left: depth == 0 ? AppSpacing.md : 0,
                right: depth == 0 ? AppSpacing.xs : 0,
              ),
              child: ThreadCommentTile(
                key: ValueKey<String>(comment.replies[i].id),
                comment: comment.replies[i],
                onUpvoteComment: onUpvoteComment,
                onReplyToComment: onReplyToComment,
                depth: depth + 1,
                hasNextSibling: i < comment.replies.length - 1,
              ),
            ),
        ],
      ),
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
    final activeColor = isDark ? AppColors.darkRose : colors.accentBlue;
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
                  horizontal: 6,
                  vertical: 6,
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
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                      ).copyWith(
                        color: fg,
                        fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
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
