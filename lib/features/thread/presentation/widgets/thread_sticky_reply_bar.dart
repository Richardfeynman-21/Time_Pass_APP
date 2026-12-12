import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_icon_button.dart';

/// Sticky floating capsule reply dock matching Stitch `02` & `43`.
class ThreadStickyReplyBar extends StatelessWidget {
  const ThreadStickyReplyBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.currentUserHandle,
    required this.onSend,
    this.replyingToHandle,
    this.onCancelReplyTarget,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String currentUserHandle;
  final VoidCallback onSend;
  final String? replyingToHandle;
  final VoidCallback? onCancelReplyTarget;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final capsuleBg = isDark
        ? const Color(0xFF222328).withValues(alpha: 0.95)
        : AppColors.lightSurfaceContainerHigh.withValues(alpha: 0.95);
    final sendBg = isDark ? AppColors.darkRose : AppColors.lightInkPrimary;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screenMargin,
          AppSpacing.xs,
          AppSpacing.screenMargin,
          AppSpacing.md,
        ),
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.bottomCenter,
                  child: replyingToHandle != null
                      ? Container(
                          margin: const EdgeInsets.only(bottom: AppSpacing.xxs),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          decoration: BoxDecoration(
                            color: colors.cardSurface,
                            borderRadius: AppRadius.fullAll,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                Icons.subdirectory_arrow_right,
                                size: 16,
                                color: isDark
                                    ? AppColors.darkRose
                                    : colors.primaryAction,
                              ),
                              const SizedBox(width: AppSpacing.xs),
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
                  constraints: const BoxConstraints(minHeight: 48),
                  padding: const EdgeInsets.only(left: 16, right: 4),
                  decoration: BoxDecoration(
                    color: capsuleBg,
                    borderRadius: AppRadius.fullAll,
                    border: Border.all(color: colors.border, width: 1),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.lock_outline,
                        size: 18,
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
                          onSubmitted: (_) => onSend(),
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkPrimary,
                            fontSize: 13.5,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Reply as $currentUserHandle…',
                            hintStyle: textTheme.bodySmall?.copyWith(
                              color: colors.inkMuted,
                              fontSize: 13.5,
                            ),
                            isDense: true,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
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
    );
  }
}
