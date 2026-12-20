import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_gender_tag.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_media_viewer.dart';
import '../../../../core/widgets/trashly_post_media_preview.dart';
import '../../../feed/domain/models/feed_models.dart';
import '../../../feed/presentation/widgets/feed_poll_section.dart';
import '../../../feed/presentation/widgets/whisper_audio_player.dart';
import '../../domain/models/thread_models.dart';

/// X-style focal original post view for Thread Detail (`/thread/:id`).
class ThreadOpCard extends StatelessWidget {
  const ThreadOpCard({
    super.key,
    required this.thread,
    required this.onUpvote,
    required this.onDownvote,
    required this.onShare,
    required this.onBookmark,
    this.onMoreOptions,
    this.onVotePoll,
    this.isAudioPlaying = false,
    this.audioProgress = 0.0,
    this.onToggleAudioPlay,
    this.authorAvatarEmojiOverride,
  });

  final ThreadDetail thread;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;
  final VoidCallback onShare;
  final VoidCallback onBookmark;
  final VoidCallback? onMoreOptions;
  final ValueChanged<String>? onVotePoll;
  final bool isAudioPlaying;
  final double audioProgress;
  final VoidCallback? onToggleAudioPlay;
  final String? authorAvatarEmojiOverride;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final hasImage =
        thread.imageUrl != null && thread.imageUrl!.trim().isNotEmpty;
    final avatarBg = isDark
        ? const Color(0xFF222328)
        : AppColors.lightSurfaceContainerHigh;

    final metaParts = <String>[
      if (thread.authorMeta.trim().isNotEmpty) thread.authorMeta.trim(),
      if (thread.zoneLabel != null && thread.zoneLabel!.trim().isNotEmpty)
        thread.zoneLabel!.trim(),
    ];

    return ColoredBox(
      color: colors.canvas,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (thread.isReported || thread.isMuted) ...<Widget>[
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xxs,
                    children: <Widget>[
                      if (thread.isReported)
                        const TrashlyBadge(
                          label: 'Reported',
                          tone: TrashlyBadgeTone.warning,
                          icon: Icons.flag_outlined,
                        ),
                      if (thread.isMuted)
                        const TrashlyBadge(
                          label: 'Muted',
                          tone: TrashlyBadgeTone.neutral,
                          icon: Icons.notifications_off_outlined,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xs),
                ],

                // X-style Focal Author Row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    TrashlyAvatar(
                      imageUrl: thread.authorAvatarUrl,
                      assetPath: TrashlyAnonAvatars.assetForPost(
                        itemId: 'post:${thread.id}',
                        authorHandle: thread.authorHandle,
                      ),
                      emoji:
                          authorAvatarEmojiOverride ?? thread.authorAvatarEmoji,
                      initials: _initialsFromHandle(thread.authorHandle),
                      size: 38,
                      backgroundColor: avatarBg,
                      borderColor: colors.border,
                      semanticLabel: '${thread.authorHandle} avatar',
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Wrap(
                            spacing: 6,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              Text(
                                thread.authorHandle,
                                style: textTheme.titleSmall?.copyWith(
                                  color: colors.inkPrimary,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (TrashlyGenderTag.isDisplayable(
                                  thread.genderLabel))
                                TrashlyGenderTag(
                                  label: thread.genderLabel,
                                  compact: true,
                                ),
                              if (thread.authorBadge != null &&
                                  thread.authorBadge!.trim().isNotEmpty)
                                TrashlyBadge(
                                  label: thread.authorBadge!,
                                  tone: TrashlyBadgeTone.purple,
                                ),
                              if (thread.kind == FeedPostKind.whisperAudio)
                                TrashlyBadge(
                                  label:
                                      'Whisper · ${thread.audioDurationLabel ?? '0:18'}',
                                  icon: Icons.mic_none,
                                  tone: TrashlyBadgeTone.purple,
                                ),
                            ],
                          ),
                          if (metaParts.isNotEmpty) ...<Widget>[
                            const SizedBox(height: 1),
                            Text(
                              metaParts.join(' · '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelSmall?.copyWith(
                                color: colors.inkMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (onMoreOptions != null)
                      TrashlyIconButton(
                        icon: Icons.more_horiz,
                        semanticLabel: 'Thread options',
                        iconColor: colors.inkMuted,
                        visualSize: 34,
                        iconSize: 19,
                        onPressed: onMoreOptions,
                      ),
                  ],
                ),

                const SizedBox(height: 8),

                // Focal Post Headline & Body Copy (deduplicated if same lead text)
                Builder(
                  builder: (context) {
                    final display = resolvePostDisplayContent(
                      thread.title,
                      thread.body,
                    );
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        if (display.title.isNotEmpty) ...<Widget>[
                          Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.xs),
                            child: Text(
                              display.title,
                              style: textTheme.titleMedium?.copyWith(
                                color: colors.inkPrimary,
                                fontSize: 16.5,
                                fontWeight: FontWeight.w700,
                                height: 1.24,
                                letterSpacing: -0.25,
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                        ],
                        if (display.body.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(right: AppSpacing.xs),
                            child: Text(
                              display.body,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.inkPrimary,
                                fontSize: 14.5,
                                height: 1.38,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),

                // Attached Snapshot
                if (hasImage) ...<Widget>[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: _ThreadMediaPreview(
                      imageUrls: thread.imageUrls.isNotEmpty
                          ? thread.imageUrls
                          : <String>[thread.imageUrl!.trim()],
                      caption: thread.imageCaption,
                      postContext: MediaViewerPostContext(
                        authorHandle: thread.authorHandle,
                        authorMeta: thread.authorMeta,
                        bodyText: thread.body,
                        score: thread.score,
                        isLiked: thread.userVote == ThreadVoteDirection.up,
                        commentCount: thread.totalResponses,
                        isBookmarked: thread.isBookmarked,
                        onLike: onUpvote,
                        onBookmark: onBookmark,
                        onShare: onShare,
                      ),
                    ),
                  ),
                ],

                // Audio Whisper Player (when thread is an audio whisper)
                if (thread.hasAudio) ...<Widget>[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: WhisperAudioPlayer(
                      durationLabel: thread.audioDurationLabel ?? '0:18',
                      waveformBars: thread.waveformBars,
                      isPlaying: isAudioPlaying,
                      progress: audioProgress,
                      voiceMask: thread.voiceMask,
                      onTogglePlay: onToggleAudioPlay ?? () {},
                      compact: true,
                    ),
                  ),
                ],

                // Interactive Poll
                if (thread.poll != null) ...<Widget>[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.xs),
                    child: FeedPollSection(
                      poll: thread.poll!,
                      onVoteOption: onVotePoll,
                    ),
                  ),
                ],

                // Guess Who Clues
                if (thread.clues.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final clue in thread.clues)
                        TrashlyBadge(
                          label: clue,
                          tone: TrashlyBadgeTone.warning,
                        ),
                    ],
                  ),
                ],

                // Tags
                if (thread.tags.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      for (final tag in thread.tags)
                        TrashlyBadge(
                          label: tag,
                          tone: TrashlyBadgeTone.neutral,
                        ),
                    ],
                  ),
                ],

                const SizedBox(height: 6),
              ],
            ),
          ),

          // X-Style Engagement Divider & Action Strip
          Divider(height: 1, thickness: 1, color: colors.divider),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 2,
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 4,
                runSpacing: 2,
                children: <Widget>[
                  _ThreadVoteStepper(
                    score: thread.score,
                    userVote: thread.userVote,
                    onUpvote: onUpvote,
                    onDownvote: onDownvote,
                  ),
                  _ResponseCountLabel(count: thread.totalResponses),
                  TrashlyIconButton(
                    icon: thread.isBookmarked
                        ? Icons.bookmark
                        : Icons.bookmark_border,
                    semanticLabel: 'Bookmark thread',
                    iconColor: thread.isBookmarked
                        ? (isDark ? AppColors.darkRose : colors.accentBlue)
                        : colors.inkMuted,
                    iconSize: 19,
                    visualSize: 36,
                    onPressed: onBookmark,
                  ),
                  _ShareActionButton(onPressed: onShare),
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: colors.divider),
        ],
      ),
    );
  }

  static String _initialsFromHandle(String handle) {
    final cleaned = handle.replaceFirst('@', '').trim();
    if (cleaned.isEmpty) return 'UN';
    final parts = cleaned.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final first = String.fromCharCodes(parts[0].runes.take(1));
      final second = String.fromCharCodes(parts[1].runes.take(1));
      return '$first$second'.toUpperCase();
    }
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }
}

class _ThreadMediaPreview extends StatelessWidget {
  const _ThreadMediaPreview({
    required this.imageUrls,
    this.caption,
    this.postContext,
  });

  final List<String> imageUrls;
  final String? caption;
  final MediaViewerPostContext? postContext;

  @override
  Widget build(BuildContext context) {
    final media = TrashlyPostMediaPreview(
      imageUrls: imageUrls,
      caption: caption,
      postContext: postContext,
      offlineFallbackLabel: 'Campus snapshot unavailable offline',
    );
    if (caption == null || caption!.trim().isEmpty) {
      return media;
    }
    return Stack(
      children: <Widget>[
        media,
        Positioned(
          left: AppSpacing.sm,
          right: AppSpacing.sm,
          bottom: AppSpacing.sm,
          child: IgnorePointer(
            child: Align(
              alignment: Alignment.centerLeft,
              child: TrashlyBadge(
                label: caption!,
                icon: Icons.location_on_outlined,
                tone: TrashlyBadgeTone.neutral,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ThreadVoteStepper extends StatelessWidget {
  const _ThreadVoteStepper({
    required this.score,
    required this.userVote,
    required this.onUpvote,
    required this.onDownvote,
  });

  final int score;
  final ThreadVoteDirection userVote;
  final VoidCallback onUpvote;
  final VoidCallback onDownvote;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isUp = userVote == ThreadVoteDirection.up;
    final isDown = userVote == ThreadVoteDirection.down;

    final activeUpColor = isDark ? AppColors.darkRose : colors.accentBlue;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        TrashlyIconButton(
          icon: Icons.north,
          semanticLabel: 'Upvote thread',
          visualSize: 34,
          iconSize: 18,
          iconColor: isUp ? activeUpColor : colors.inkMuted,
          backgroundColor:
              isUp ? activeUpColor.withValues(alpha: 0.14) : null,
          onPressed: onUpvote,
        ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 22),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 160),
            child: Text(
              '$score',
              key: ValueKey<int>(score),
              textAlign: TextAlign.center,
              style: AppTypography.tabular(
                textTheme.labelLarge ??
                    const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
              ).copyWith(
                color: isUp
                    ? activeUpColor
                    : (isDown ? colors.accentRed : colors.inkPrimary),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        TrashlyIconButton(
          icon: Icons.south,
          semanticLabel: 'Downvote thread',
          visualSize: 34,
          iconSize: 18,
          iconColor: isDown ? colors.accentRed : colors.inkMuted,
          backgroundColor: isDown ? colors.accentRedTint : null,
          onPressed: onDownvote,
        ),
      ],
    );
  }
}

class _ResponseCountLabel extends StatelessWidget {
  const _ResponseCountLabel({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.chat_bubble_outline,
            size: 17,
            color: colors.inkMuted,
          ),
          const SizedBox(width: 5),
          Text(
            '$count',
            style: AppTypography.tabular(
              textTheme.labelMedium ??
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ).copyWith(color: colors.inkMuted, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _ShareActionButton extends StatelessWidget {
  const _ShareActionButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;

    return Tooltip(
      message: 'Share thread',
      child: Semantics(
        button: true,
        label: 'Share thread',
        child: Material(
          color: Colors.transparent,
          elevation: 0,
          borderRadius: AppRadius.fullAll,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              onPressed();
            },
            borderRadius: AppRadius.fullAll,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                heightFactor: 1.0,
                child: Icon(
                  Icons.share,
                  size: 18,
                  color: colors.inkMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
