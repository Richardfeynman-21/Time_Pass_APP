import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_media_viewer.dart';
import '../../domain/models/messages_models.dart';

/// Stitch chat bubble supporting received/sent styling, blue-gradient outbound
/// bubbles, peer avatar alignment, reaction badge, `Seen` receipt, and long-press.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    this.avatarImageUrl,
    this.avatarInitials,
    this.avatarEmoji,
    this.showPeerAvatar = false,
    this.isFirstInGroup = true,
    this.isLastInGroup = true,
    this.reactionEmoji,
    this.showSeenReceipt = false,
    this.onLongPress,
    this.isAudioPlaying = false,
    this.audioProgress = 0.0,
    this.onToggleAudio,
  });

  final ChatMessage message;
  final String? avatarImageUrl;
  final String? avatarInitials;
  final String? avatarEmoji;
  final bool showPeerAvatar;
  final bool isFirstInGroup;
  final bool isLastInGroup;
  final String? reactionEmoji;
  final bool showSeenReceipt;
  final VoidCallback? onLongPress;
  final bool isAudioPlaying;
  final double audioProgress;
  final VoidCallback? onToggleAudio;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.78;
    final isOutbound = message.isOutbound;

    final receivedBg =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle;
    final receivedBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final receivedInk = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;

    final borderRadius = BorderRadius.only(
      topLeft: Radius.circular(
        !isOutbound && !isFirstInGroup ? 6 : 18,
      ),
      bottomLeft: Radius.circular(
        !isOutbound && isFirstInGroup ? 6 : 18,
      ),
      topRight: Radius.circular(
        isOutbound && !isFirstInGroup ? 6 : 18,
      ),
      bottomRight: Radius.circular(
        isOutbound && isFirstInGroup ? 6 : 18,
      ),
    );

    final Widget bubble = GestureDetector(
      onLongPress: onLongPress,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            constraints: BoxConstraints(maxWidth: maxBubbleWidth),
            decoration: BoxDecoration(
              gradient: isOutbound
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        AppColors.sparksGradientStart,
                        AppColors.sparksGradientMid,
                        AppColors.sparksGradientEnd,
                      ],
                    )
                  : null,
              color: isOutbound ? null : receivedBg,
              borderRadius: borderRadius,
              border: isOutbound
                  ? null
                  : Border.all(color: receivedBorder, width: 1),
              boxShadow: isOutbound
                  ? const <BoxShadow>[
                      BoxShadow(
                        color: Color(0x14000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 9,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (message.replyPreviewText != null &&
                    message.replyPreviewText!.isNotEmpty) ...<Widget>[
                  Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isOutbound
                          ? Colors.white.withValues(alpha: 0.16)
                          : (isDark
                              ? AppColors.darkCardSurface
                              : Colors.black.withValues(alpha: 0.05)),
                      borderRadius: AppRadius.smAll,
                    ),
                    child: Text(
                      message.replyPreviewText!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: isOutbound
                            ? Colors.white.withValues(alpha: 0.85)
                            : mutedColor,
                      ),
                    ),
                  ),
                ],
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
                        height: 160,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.broken_image_outlined,
                          size: 28,
                        ),
                      ),
                    ),
                  ),
                  if (message.text.trim().isNotEmpty) const SizedBox(height: 6),
                ],
                if (message.hasAudio) ...<Widget>[
                  _ChatVoiceNotePlayer(
                    durationLabel: message.audioDurationLabel ?? '0:05',
                    isOutbound: isOutbound,
                    inkColor: isOutbound ? Colors.white : receivedInk,
                    isPlaying: isAudioPlaying,
                    progress: audioProgress,
                    onTogglePlay: onToggleAudio,
                  ),
                  if (message.text.trim().isNotEmpty) const SizedBox(height: 6),
                ],
                if (message.text.trim().isNotEmpty)
                  Text(
                    message.text,
                    style: TextStyle(
                      fontSize: 15,
                      height: 1.38,
                      color: isOutbound ? Colors.white : receivedInk,
                    ),
                  ),
              ],
            ),
          ),
          if (reactionEmoji != null)
            Positioned(
              right: isOutbound ? null : 8,
              left: isOutbound ? 8 : null,
              bottom: -10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkCardSurface
                      : AppColors.lightSurface,
                  borderRadius: AppRadius.fullAll,
                  border: Border.all(color: receivedBorder, width: 1),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x14000000),
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                child: Text(
                  reactionEmoji!,
                  style: const TextStyle(fontSize: 11, height: 1.1),
                ),
              ),
            ),
        ],
      ),
    );

    final double bottomExtra = reactionEmoji != null ? 10 : 0;

    if (isOutbound) {
      return Padding(
        padding: EdgeInsets.only(bottom: bottomExtra),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Align(
              alignment: Alignment.centerRight,
              child: bubble,
            ),
            if (showSeenReceipt) ...<Widget>[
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
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: bottomExtra),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          if (showPeerAvatar)
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.xs, bottom: 2),
              child: TrashlyAvatar(
                imageUrl: avatarImageUrl,
                initials: avatarInitials,
                emoji: avatarEmoji,
                size: 28,
                backgroundColor: isDark
                    ? AppColors.darkSurfaceElevated
                    : AppColors.lightBlueSoft,
                borderColor: receivedBorder,
                semanticLabel: '${message.senderLabel} avatar',
              ),
            )
          else
            const SizedBox(width: 36),
          Flexible(child: bubble),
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
