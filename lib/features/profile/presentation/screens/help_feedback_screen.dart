import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../providers/profile_provider.dart';
import '../widgets/profile_header.dart';
import '../widgets/profile_settings_widgets.dart';
import '../widgets/profile_shared_widgets.dart';
import '../widgets/profile_sheets.dart';

class _ContactEntry {
  const _ContactEntry({
    required this.icon,
    required this.title,
    required this.value,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String value;
  final String subtitle;
}

class _FaqEntry {
  const _FaqEntry({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;
}

const List<_ContactEntry> _kSupportContacts = <_ContactEntry>[
  _ContactEntry(
    icon: Icons.admin_panel_settings_outlined,
    title: 'Admin & Moderation',
    value: 'admin@trashly.me',
    subtitle: 'Safety reports, content appeals & community moderation',
  ),
  _ContactEntry(
    icon: Icons.support_agent_outlined,
    title: 'Technical Support',
    value: 'support@trashly.me',
    subtitle: 'Bug reports, sign-in help & app diagnostics',
  ),
  _ContactEntry(
    icon: Icons.gavel_outlined,
    title: 'Campus Grievance Desk',
    value: 'grievance@trashly.me',
    subtitle: 'Escalations & student safety concerns',
  ),
  _ContactEntry(
    icon: Icons.call_outlined,
    title: 'Support Helpline',
    value: '+91 870 246 8000',
    subtitle: 'Mon–Sat · 9:00 AM – 6:00 PM IST',
  ),
];

const List<_FaqEntry> _kFaqs = <_FaqEntry>[
  _FaqEntry(
    question: 'Is my real identity ever shown on posts or confessions?',
    answer:
        'No. Feed posts, threads, and confessions only show your @handle or anonymous alias. In Campus Connect, your identity is revealed only when both people mutually opt in.',
  ),
  _FaqEntry(
    question: 'Why are my campus email and gender locked?',
    answer:
        'Your NITW email and verified profile details are locked after onboarding to keep the community student-only and prevent impersonation.',
  ),
  _FaqEntry(
    question: 'How do I report harassment, spam, or doxxing?',
    answer:
        'Tap the options menu (···) on any post, thread, or chat to report immediately, or email admin@trashly.me with details for urgent review.',
  ),
  _FaqEntry(
    question: 'How do Whisper audio voice masks work?',
    answer:
        'Whisper clips apply voice masking before upload so your natural voice is never published on the feed or threads.',
  ),
  _FaqEntry(
    question: 'What happens when I delete my account?',
    answer:
        'Deleting your account permanently removes your profile, match deck, bookmarks, and active session from Trashly. This action cannot be undone.',
  ),
];

/// Dedicated Help & Feedback page (`/profile/help`) with admin contacts,
/// FAQs, feedback submission, and permanent account deletion.
class HelpFeedbackScreen extends ConsumerStatefulWidget {
  const HelpFeedbackScreen({super.key});

  @override
  ConsumerState<HelpFeedbackScreen> createState() => _HelpFeedbackScreenState();
}

class _HelpFeedbackScreenState extends ConsumerState<HelpFeedbackScreen> {
  final TextEditingController _feedbackController = TextEditingController();
  bool _isSendingFeedback = false;
  bool _isDeletingAccount = false;
  int? _expandedFaqIndex = 0;

  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  void _copyContact(_ContactEntry entry) {
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      Clipboard.setData(ClipboardData(text: entry.value))
          .then((_) {}, onError: (_) {}),
    );
    showStitchToast(
      context,
      'Copied ${entry.value} to clipboard',
      icon: Icons.copy_outlined,
    );
  }

  Future<void> _submitFeedback() async {
    if (_isSendingFeedback) return;
    setState(() => _isSendingFeedback = true);
    final error = await ref
        .read(profileProvider.notifier)
        .submitFeedback(_feedbackController.text);
    if (!mounted) return;
    setState(() => _isSendingFeedback = false);
    if (error != null) {
      showStitchToast(
        context,
        error,
        icon: Icons.error_outline,
        iconColor: context.trashlyColors.error,
      );
      return;
    }
    _feedbackController.clear();
    FocusScope.of(context).unfocus();
    showStitchToast(
      context,
      'Feedback sent',
      icon: Icons.check_circle,
    );
  }

  Future<void> _handleDeleteAccount() async {
    if (_isDeletingAccount) return;
    _isDeletingAccount = true;
    try {
      final confirmed = await showDeleteAccountDialog(context);
      if (!confirmed || !mounted) return;
      final error = await ref.read(profileProvider.notifier).deleteAccount();
      if (!mounted) return;
      if (error != null) {
        showStitchToast(
          context,
          error,
          icon: Icons.error_outline,
          iconColor: context.trashlyColors.error,
        );
        return;
      }
      showStitchToast(
        context,
        'Account deleted',
        icon: Icons.check_circle,
      );
      final router = GoRouter.maybeOf(context);
      if (router != null) {
        router.go(AppRoutes.signIn);
      }
    } finally {
      _isDeletingAccount = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final accent = ProfileStyleTokens.accentSolid(context);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: colors.canvas,
      body: Column(
        children: <Widget>[
          const ProfileHeader(
            title: 'Help & Feedback',
            backLabel: 'Profile',
            fallbackRoute: AppRoutes.profile,
          ),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xl,
              ),
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 448),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const ProfileSectionLabel(
                          label: 'Admin & Support Contacts',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        ProfileGroupedListCard(
                          children: <Widget>[
                            for (final entry in _kSupportContacts)
                              _ContactTile(
                                entry: entry,
                                onTap: () => _copyContact(entry),
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        const ProfileSectionLabel(
                          label: 'Frequently Asked Questions',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        ProfileGroupedListCard(
                          children: <Widget>[
                            for (var i = 0; i < _kFaqs.length; i++)
                              _FaqTile(
                                entry: _kFaqs[i],
                                isExpanded: _expandedFaqIndex == i,
                                onToggle: () {
                                  unawaited(HapticFeedback.selectionClick());
                                  setState(() {
                                    _expandedFaqIndex =
                                        _expandedFaqIndex == i ? null : i;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        const ProfileSectionLabel(label: 'Send Feedback'),
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          decoration: BoxDecoration(
                            color: colors.cardSurface,
                            borderRadius: AppRadius.cardXlAll,
                            border: Border.all(color: colors.border, width: 1),
                          ),
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                'Send feedback to Trashly campus team',
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.inkMuted,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              TextField(
                                controller: _feedbackController,
                                maxLines: 3,
                                style: textTheme.bodySmall?.copyWith(
                                  color: colors.inkPrimary,
                                ),
                                decoration: InputDecoration(
                                  hintText: 'Tell us what could be better...',
                                  filled: true,
                                  fillColor:
                                      ProfileStyleTokens.subtleSurface(context),
                                  border: OutlineInputBorder(
                                    borderRadius: AppRadius.inputAll,
                                    borderSide: BorderSide(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: AppRadius.inputAll,
                                    borderSide: BorderSide(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: AppRadius.inputAll,
                                    borderSide: BorderSide(
                                      color: accent,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              ProfileCtaButton(
                                label: 'Save & Send',
                                onPressed: _isSendingFeedback
                                    ? null
                                    : () => unawaited(_submitFeedback()),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.divider,
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        const ProfileSectionLabel(
                          label: 'Account & Danger Zone',
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Material(
                          color: colors.accentRedTint,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.inputAll,
                            side: BorderSide(
                              color: colors.accentRedBorder,
                              width: 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              unawaited(HapticFeedback.mediumImpact());
                              unawaited(_handleDeleteAccount());
                            },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 56),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm,
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: colors.cardSurface,
                                        borderRadius: AppRadius.mdAll,
                                      ),
                                      alignment: Alignment.center,
                                      child: Icon(
                                        Icons.delete_forever,
                                        size: 20,
                                        color: colors.error,
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Text(
                                            'Delete account',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                textTheme.bodyMedium?.copyWith(
                                              color: colors.error,
                                              fontWeight: FontWeight.w600,
                                              fontSize: 14,
                                            ),
                                          ),
                                          Text(
                                            'Permanently erase profile, matches & posts',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style:
                                                textTheme.labelMedium?.copyWith(
                                              color: colors.error,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Icon(
                                      Icons.chevron_right,
                                      size: 20,
                                      color: colors.error,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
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

class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.entry,
    required this.onTap,
  });

  final _ContactEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      elevation: 0,
      child: InkWell(
        onTap: onTap,
        highlightColor: colors.surfacePressed.withValues(alpha: 0.4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget + 8,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: ProfileStyleTokens.subtleSurface(context),
                    borderRadius: AppRadius.mdAll,
                  ),
                  alignment: Alignment.center,
                  child: Icon(entry.icon, size: 19, color: colors.inkPrimary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        entry.title,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        entry.value,
                        style: textTheme.labelMedium?.copyWith(
                          color: ProfileStyleTokens.accentText(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        entry.subtitle,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.inkMuted,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(Icons.copy_outlined, size: 17, color: colors.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FaqTile extends StatelessWidget {
  const _FaqTile({
    required this.entry,
    required this.isExpanded,
    required this.onToggle,
  });

  final _FaqEntry entry;
  final bool isExpanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      elevation: 0,
      child: InkWell(
        onTap: onToggle,
        highlightColor: colors.surfacePressed.withValues(alpha: 0.4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        entry.question,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    AnimatedRotation(
                      turns: isExpanded ? 0.5 : 0.0,
                      duration: const Duration(milliseconds: 180),
                      child: Icon(
                        Icons.expand_more,
                        size: 20,
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topLeft,
                  child: isExpanded
                      ? Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            entry.answer,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.inkMuted,
                              height: 1.4,
                            ),
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
