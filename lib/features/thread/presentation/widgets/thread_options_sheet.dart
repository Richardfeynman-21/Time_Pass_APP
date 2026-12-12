import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../domain/models/thread_models.dart';

/// Thread options sheet implementing Stitch `02` & `43` context menu actions
/// (`Report Whisper`, `Mute Author`, `Hide from Feed`, plus archive & cancel).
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
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.sm,
          AppSpacing.screenMargin,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colors.borderSubtle,
                  borderRadius: AppRadius.fullAll,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Thread Options',
              style: textTheme.titleMedium?.copyWith(color: colors.inkPrimary),
            ),
            const SizedBox(height: AppSpacing.sm),
            _SheetOptionRow(
              icon: thread.isBookmarked
                  ? Icons.bookmark
                  : Icons.bookmark_border,
              label: thread.isBookmarked
                  ? 'Remove from Archives'
                  : 'Save Thread to Archives',
              onTap: () {
                Navigator.of(context).pop();
                onToggleArchive();
              },
            ),
            const SizedBox(height: AppSpacing.xxs),
            _SheetOptionRow(
              icon: Icons.flag_outlined,
              label: 'Report Whisper',
              onTap: () {
                Navigator.of(context).pop();
                onReport();
              },
            ),
            const SizedBox(height: AppSpacing.xxs),
            _SheetOptionRow(
              icon: thread.isMuted
                  ? Icons.notifications_active_outlined
                  : Icons.block,
              label: thread.isMuted ? 'Unmute Author' : 'Mute Author',
              onTap: () {
                Navigator.of(context).pop();
                onToggleMute();
              },
            ),
            if (onHideFromFeed != null) ...<Widget>[
              const SizedBox(height: AppSpacing.xxs),
              _SheetOptionRow(
                icon: Icons.visibility_off_outlined,
                label: thread.isHidden ? 'Show in Feed' : 'Hide from Feed',
                isDestructive: true,
                onTap: () {
                  Navigator.of(context).pop();
                  onHideFromFeed!();
                },
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            TrashlyButton(
              label: 'Cancel',
              variant: TrashlyButtonVariant.subtle,
              isExpanded: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOptionRow extends StatelessWidget {
  const _SheetOptionRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final fg = isDestructive ? colors.error : colors.inkPrimary;
    final iconColor = isDestructive ? colors.error : colors.inkMuted;

    return Material(
      color: Colors.transparent,
      elevation: 0,
      borderRadius: AppRadius.mdAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          unawaited(
            isDestructive
                ? HapticFeedback.mediumImpact()
                : HapticFeedback.selectionClick(),
          );
          onTap();
        },
        borderRadius: AppRadius.mdAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: iconColor),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodyMedium?.copyWith(
                      color: fg,
                      fontWeight: FontWeight.w500,
                    ),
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
