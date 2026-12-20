import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_icon_button.dart';

/// Flush X-style sticky reply composer docked at the bottom of a thread.
class ThreadStickyReplyBar extends StatelessWidget {
  const ThreadStickyReplyBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.currentUserHandle,
    required this.onSend,
    this.isSending = false,
    this.replyingToHandle,
    this.onCancelReplyTarget,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String currentUserHandle;
  final VoidCallback onSend;
  final bool isSending;
  final String? replyingToHandle;
  final VoidCallback? onCancelReplyTarget;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final capsuleBg = colors.surfaceRecessed;
    final sendBg = isDark ? AppColors.darkRose : AppColors.lightInkPrimary;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.canvas,
        border: Border(
          top: BorderSide(color: colors.divider, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            6,
            AppSpacing.sm,
            6,
          ),
          child: Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.bottomCenter,
                    child: replyingToHandle != null
                        ? Padding(
                            padding: const EdgeInsets.only(
                              left: AppSpacing.xs,
                              bottom: 4,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.subdirectory_arrow_right,
                                  size: 15,
                                  color: isDark
                                      ? AppColors.darkRose
                                      : colors.accentBlue,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Replying to $replyingToHandle',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelMedium?.copyWith(
                                      color: colors.inkPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                TrashlyIconButton(
                                  icon: Icons.close,
                                  semanticLabel: 'Cancel reply target',
                                  iconSize: 16,
                                  visualSize: 32,
                                  iconColor: colors.inkMuted,
                                  onPressed: onCancelReplyTarget,
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  Container(
                    padding: const EdgeInsets.only(left: 14, right: 2),
                    decoration: BoxDecoration(
                      color: capsuleBg,
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : colors.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: colors.inkMuted,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: TextField(
                            controller: controller,
                            focusNode: focusNode,
                            minLines: 1,
                            maxLines: 3,
                            textInputAction: TextInputAction.send,
                            onSubmitted: isSending ? null : (_) => onSend(),
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.inkPrimary,
                              fontSize: 14,
                              height: 1.25,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Reply as $currentUserHandle…',
                              hintStyle: textTheme.bodySmall?.copyWith(
                                color: colors.inkMuted,
                                fontSize: 14,
                                height: 1.25,
                              ),
                              isDense: true,
                              filled: false,
                              constraints: const BoxConstraints(),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                            ),
                          ),
                        ),
                        if (isSending)
                          const SizedBox(
                            width: AppSpacing.minTouchTarget,
                            height: AppSpacing.minTouchTarget,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          )
                        else
                          TrashlyIconButton(
                            icon: Icons.arrow_upward,
                            semanticLabel: 'Send reply',
                            backgroundColor: sendBg,
                            iconColor: Colors.white,
                            visualSize: 34,
                            iconSize: 18,
                            onPressed: onSend,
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
    );
  }
}
