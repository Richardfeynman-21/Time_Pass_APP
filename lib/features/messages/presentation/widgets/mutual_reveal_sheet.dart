import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../domain/models/messages_models.dart';
import '../providers/messages_provider.dart';

/// Opens the double-blind mutual identity reveal modal bottom sheet.
Future<void> showMutualRevealSheet(
  BuildContext context, {
  required String chatId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => MutualRevealSheet(chatId: chatId),
  );
}

/// Double-blind consent bottom sheet for requesting mutual identity reveal.
class MutualRevealSheet extends ConsumerStatefulWidget {
  const MutualRevealSheet({
    super.key,
    required this.chatId,
  });

  final String chatId;

  @override
  ConsumerState<MutualRevealSheet> createState() => _MutualRevealSheetState();
}

class _MutualRevealSheetState extends ConsumerState<MutualRevealSheet> {
  bool _isSubmitting = false;

  Future<void> _handleRequest() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final err = await ref
          .read(messagesProvider.notifier)
          .requestMutualReveal(widget.chatId);
      if (!mounted) return;
      if (err != null) {
        showStitchToast(
          context,
          err,
          icon: Icons.error_outline,
          iconColor: context.trashlyColors.error,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final conversation = ref.watch(
      messagesProvider.select((state) => state.conversationById(widget.chatId)),
    );

    if (conversation == null) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                'Conversation unavailable',
                style: textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.md),
              TrashlyButton(
                label: 'Return to Conversation',
                variant: TrashlyButtonVariant.subtle,
                isExpanded: true,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      );
    }

    final revealedIdentity = conversation.visibleRealIdentity;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.only(
          left: AppSpacing.lg,
          right: AppSpacing.lg,
          top: AppSpacing.sm,
          bottom: AppSpacing.xl + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: switch (conversation.revealStatus) {
              MutualRevealStatus.selfRequested => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const _SheetHandle(),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.accentGreenTint,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.accentGreen.withValues(alpha: 0.3),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.done_all,
                        size: 24,
                        color: colors.accentGreen,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Request Dispatched',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'We notified ${conversation.handle}. If they accept during this session, both profiles will reveal together.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    TrashlyButton(
                      label: 'Return to Conversation',
                      variant: TrashlyButtonVariant.subtle,
                      isExpanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              MutualRevealStatus.mutuallyRevealed => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const _SheetHandle(),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: colors.accentBlueTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.verified_user_outlined,
                        size: 24,
                        color: colors.accentBlue,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Identity Revealed',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    if (revealedIdentity != null)
                      Text(
                        '${conversation.handle} is $revealedIdentity',
                        textAlign: TextAlign.center,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: AppSpacing.xl),
                    TrashlyButton(
                      label: 'Return to Conversation',
                      variant: TrashlyButtonVariant.subtle,
                      isExpanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              MutualRevealStatus.anonymous ||
              MutualRevealStatus.peerRequested =>
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const _SheetHandle(),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: colors.surfaceControl,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.border, width: 1),
                      ),
                      child: Icon(
                        Icons.people_outline_rounded,
                        size: 28,
                        color: colors.inkPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (conversation.revealStatus ==
                        MutualRevealStatus.peerRequested) ...<Widget>[
                      TrashlyBadge(
                        label: '${conversation.handle} requested a reveal',
                        tone: TrashlyBadgeTone.info,
                        icon: Icons.lock_open_outlined,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                    Text(
                      'Reveal Real Identity?',
                      textAlign: TextAlign.center,
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Your real campus name and branch will only be shared with ${conversation.handle} if they also accept.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceRecessed,
                        borderRadius: AppRadius.inputAll,
                        border: Border.all(color: colors.border, width: 1),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(AppSpacing.sm),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.verified_user_outlined,
                              size: 18,
                              color: colors.accentBlue,
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Flexible(
                              child: Text(
                                'Mutual consent required · One-way reveals are never sent',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.inkSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xl),
                    TrashlyButton(
                      label: 'Request Mutual Reveal',
                      leadingIcon: Icons.key_outlined,
                      isLoading: _isSubmitting,
                      isExpanded: true,
                      onPressed: _isSubmitting
                          ? null
                          : () => unawaited(_handleRequest()),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    TrashlyButton(
                      label: 'Stay Anonymous',
                      variant: TrashlyButtonVariant.ghost,
                      isExpanded: true,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
            },
          ),
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    return Container(
      width: 36,
      height: 4,
      decoration: BoxDecoration(
        color: colors.borderSubtle,
        borderRadius: AppRadius.fullAll,
      ),
    );
  }
}
