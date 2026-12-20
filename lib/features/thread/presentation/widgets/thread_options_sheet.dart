import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/trashly_action_sheet.dart';
import '../../domain/models/thread_models.dart';

/// Unified thread options sheet (`Save Thread to Archives`, `Report Whisper`,
/// `Mute Author`, `Hide from Feed`, plus `Cancel`).
class ThreadOptionsSheet extends StatelessWidget {
  const ThreadOptionsSheet({
    super.key,
    required this.thread,
    required this.onToggleArchive,
    required this.onToggleMute,
    required this.onReport,
    this.onHideFromFeed,
  });

  final ThreadDetail thread;
  final VoidCallback onToggleArchive;
  final VoidCallback onToggleMute;
  final VoidCallback onReport;
  final VoidCallback? onHideFromFeed;

  @override
  Widget build(BuildContext context) {
    final actions = <TrashlyActionItem>[
      TrashlyActionItem(
        icon: thread.isBookmarked ? Icons.bookmark : Icons.bookmark_border,
        label: thread.isBookmarked
            ? 'Remove from Archives'
            : 'Save Thread to Archives',
        subtitle: thread.isBookmarked
            ? 'Remove from saved threads'
            : 'Bookmark for later reading',
        tone: thread.isBookmarked
            ? TrashlyActionTone.accent
            : TrashlyActionTone.neutral,
        onTap: () {
          Navigator.of(context).pop();
          onToggleArchive();
        },
      ),
      TrashlyActionItem(
        icon: thread.isMuted
            ? Icons.notifications_active_outlined
            : Icons.notifications_off_outlined,
        label: thread.isMuted ? 'Unmute Author' : 'Mute Author',
        subtitle: thread.isMuted
            ? 'Resume alerts for this thread'
            : 'Silence notifications from this author',
        onTap: () {
          Navigator.of(context).pop();
          onToggleMute();
        },
      ),
      TrashlyActionItem(
        icon: Icons.flag_outlined,
        label: 'Report Whisper',
        subtitle: 'Flag for campus moderation',
        tone: TrashlyActionTone.warning,
        onTap: () {
          Navigator.of(context).pop();
          onReport();
        },
      ),
    ];

    final destructive = <TrashlyActionItem>[
      if (onHideFromFeed != null)
        TrashlyActionItem(
          icon: thread.isHidden
              ? Icons.visibility_outlined
              : Icons.visibility_off_outlined,
          label: thread.isHidden ? 'Show in Feed' : 'Hide from Feed',
          subtitle: thread.isHidden
              ? 'Restore this thread to your timeline'
              : 'Remove this thread from your feed',
          tone: TrashlyActionTone.destructive,
          onTap: () {
            Navigator.of(context).pop();
            onHideFromFeed!();
          },
        ),
    ];

    return TrashlySheetFrame(
      title: 'Thread Options',
      subtitle: thread.authorHandle,
      child: TrashlyActionSheetContent(
        actions: actions,
        destructiveActions: destructive,
      ),
    );
  }
}
