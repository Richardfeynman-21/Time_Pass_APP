import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../providers/profile_provider.dart';
import 'profile_shared_widgets.dart';

class _EmojiChoice {
  const _EmojiChoice(this.emoji, this.label);
  final String emoji;
  final String label;
}

const List<_EmojiChoice> _kAvatarChoices = <_EmojiChoice>[
  _EmojiChoice('☕', 'Anonymous'),
  _EmojiChoice('🎧', 'Whisper'),
  _EmojiChoice('🦉', 'Night Owl'),
  _EmojiChoice('🎬', 'Cinema'),
  _EmojiChoice('🍜', 'Foodie'),
  _EmojiChoice('🌙', 'Midnight'),
];

Future<void> _showProfileSheet({
  required BuildContext context,
  required String title,
  required Widget Function(BuildContext sheetContext) builder,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final textTheme = Theme.of(sheetContext).textTheme;
      final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;

      return Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Container(
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(AppRadius.cardXl),
            ),
            border: Border(
              top: BorderSide(color: colors.border, width: 1),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.xl,
            AppSpacing.xl,
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: colors.border,
                        borderRadius: AppRadius.fullAll,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          title,
                          style: textTheme.titleLarge?.copyWith(
                            color: colors.inkPrimary,
                          ),
                        ),
                      ),
                      TrashlyIconButton(
                        icon: Icons.close,
                        semanticLabel: 'Close',
                        backgroundColor:
                            ProfileStyleTokens.subtleSurface(sheetContext),
                        iconColor: colors.inkMuted,
                        visualSize: 36,
                        iconSize: 20,
                        onPressed: () => Navigator.of(sheetContext).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  builder(sheetContext),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Opens the avatar emoji picker bottom sheet.
Future<void> showAvatarPickerSheet(
  BuildContext context,
  WidgetRef ref,
  String currentEmoji,
) {
  var selected = currentEmoji;
  return _showProfileSheet(
    context: context,
    title: 'Profile photo',
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final colors = context.trashlyColors;
          final textTheme = Theme.of(context).textTheme;
          final accent = ProfileStyleTokens.accentSolid(context);
          final subtle = ProfileStyleTokens.subtleSurface(context);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              LayoutBuilder(
                builder: (context, constraints) {
                  const spacing = AppSpacing.xs;
                  final itemWidth =
                      ((constraints.maxWidth - (spacing * 2)) / 3).floorToDouble();
                  return Wrap(
                    spacing: spacing,
                    runSpacing: spacing,
                    children: _kAvatarChoices.map((choice) {
                      final isSelected = selected == choice.emoji;
                      return SizedBox(
                        width: itemWidth,
                        child: Material(
                          color: subtle,
                          shape: RoundedRectangleBorder(
                            borderRadius: AppRadius.inputAll,
                            side: BorderSide(
                              color: isSelected ? accent : colors.border,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              unawaited(HapticFeedback.selectionClick());
                              setState(() => selected = choice.emoji);
                            },
                            borderRadius: AppRadius.inputAll,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.xs,
                                vertical: AppSpacing.md,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Container(
                                    width: 48,
                                    height: 48,
                                    decoration: BoxDecoration(
                                      color: colors.cardSurface,
                                      shape: BoxShape.circle,
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      choice.emoji,
                                      style: const TextStyle(fontSize: 22),
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xs),
                                  Text(
                                    choice.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.inkPrimary,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(growable: false),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.md),
              ProfileCtaButton(
                label: 'Save',
                onPressed: () => unawaited(() async {
                  final error = await ref
                      .read(profileProvider.notifier)
                      .updateAvatarEmoji(selected);
                  if (!context.mounted) return;
                  if (error != null) {
                    showStitchToast(
                      context,
                      error,
                      icon: Icons.error_outline,
                      iconColor: context.trashlyColors.error,
                    );
                    return;
                  }
                  Navigator.of(sheetContext).pop();
                  showStitchToast(
                    context,
                    'Profile photo saved',
                    icon: Icons.check_circle,
                  );
                }()),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Opens the bio editor bottom sheet.
Future<void> showEditBioSheet(
  BuildContext context,
  WidgetRef ref,
  String currentBio,
) async {
  final controller = TextEditingController(text: currentBio);
  await _showProfileSheet(
    context: context,
    title: 'Edit bio',
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final textTheme = Theme.of(sheetContext).textTheme;
      final accent = ProfileStyleTokens.accentSolid(sheetContext);

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Short bio',
            style: textTheme.labelMedium?.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            controller: controller,
            maxLines: 3,
            maxLength: 120,
            autofocus: true,
            style: textTheme.bodySmall?.copyWith(color: colors.inkPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: ProfileStyleTokens.subtleSurface(sheetContext),
              border: OutlineInputBorder(
                borderRadius: AppRadius.inputAll,
                borderSide: BorderSide(color: colors.border, width: 1),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadius.inputAll,
                borderSide: BorderSide(color: colors.border, width: 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppRadius.inputAll,
                borderSide: BorderSide(color: accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ProfileCtaButton(
            label: 'Save',
            onPressed: () => unawaited(() async {
              final next = controller.text.trim();
              if (next.isEmpty) {
                Navigator.of(sheetContext).pop();
                return;
              }
              final error =
                  await ref.read(profileProvider.notifier).updateBio(next);
              if (!context.mounted) return;
              if (error != null) {
                showStitchToast(
                  context,
                  error,
                  icon: Icons.error_outline,
                  iconColor: context.trashlyColors.error,
                );
                return;
              }
              Navigator.of(sheetContext).pop();
              showStitchToast(
                context,
                'Bio saved',
                icon: Icons.check_circle,
              );
            }()),
          ),
        ],
      );
    },
  );
  controller.dispose();
}

/// Opens the Notifications preference bottom sheet.
Future<void> showNotificationsSheet(
  BuildContext context,
  WidgetRef ref, {
  required bool initialMatches,
  required bool initialMessages,
  required bool initialConfessions,
}) {
  var matches = initialMatches;
  var messages = initialMessages;
  var confessions = initialConfessions;

  return _showProfileSheet(
    context: context,
    title: 'Notifications',
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final subtle = ProfileStyleTokens.subtleSurface(context);

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: subtle,
                  borderRadius: AppRadius.inputAll,
                ),
                child: ProfileSwitchRow(
                  title: 'New campus matches',
                  value: matches,
                  onChanged: (v) => setState(() => matches = v),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: subtle,
                  borderRadius: AppRadius.inputAll,
                ),
                child: ProfileSwitchRow(
                  title: 'Direct messages & reveals',
                  value: messages,
                  onChanged: (v) => setState(() => messages = v),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: subtle,
                  borderRadius: AppRadius.inputAll,
                ),
                child: ProfileSwitchRow(
                  title: 'Confession replies',
                  value: confessions,
                  onChanged: (v) => setState(() => confessions = v),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              ProfileCtaButton(
                label: 'Save',
                onPressed: () => unawaited(() async {
                  final error = await ref
                      .read(profileProvider.notifier)
                      .updateNotifications(
                        matches: matches,
                        messages: messages,
                        confessions: confessions,
                      );
                  if (!context.mounted) return;
                  if (error != null) {
                    showStitchToast(
                      context,
                      error,
                      icon: Icons.error_outline,
                      iconColor: context.trashlyColors.error,
                    );
                    return;
                  }
                  Navigator.of(sheetContext).pop();
                  showStitchToast(
                    context,
                    'Notification preferences saved',
                    icon: Icons.check_circle,
                  );
                }()),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Opens the Appearance bottom sheet toggling [themeModeProvider].
Future<void> showAppearanceSheet(BuildContext context, WidgetRef ref) {
  final currentDark = Theme.of(context).brightness == Brightness.dark;
  var pendingDark = currentDark;

  return _showProfileSheet(
    context: context,
    title: 'Appearance',
    builder: (sheetContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          final colors = context.trashlyColors;
          final textTheme = Theme.of(context).textTheme;
          final accent = ProfileStyleTokens.accentSolid(context);
          final subtle = ProfileStyleTokens.subtleSurface(context);

          Widget buildModeCard({
            required String label,
            required IconData icon,
            required bool selected,
            required VoidCallback onTap,
          }) {
            return Expanded(
              child: Material(
                color: subtle,
                shape: RoundedRectangleBorder(
                  borderRadius: AppRadius.inputAll,
                  side: BorderSide(
                    color: selected ? accent : colors.border,
                    width: selected ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    onTap();
                  },
                  borderRadius: AppRadius.inputAll,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 84),
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.md),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(icon, size: 24, color: colors.inkPrimary),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.inkPrimary,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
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

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  buildModeCard(
                    label: 'Light',
                    icon: Icons.light_mode_outlined,
                    selected: !pendingDark,
                    onTap: () => setState(() => pendingDark = false),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  buildModeCard(
                    label: 'AMOLED Dark',
                    icon: Icons.dark_mode_outlined,
                    selected: pendingDark,
                    onTap: () => setState(() => pendingDark = true),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              ProfileCtaButton(
                label: 'Save',
                onPressed: () {
                  ref.read(themeModeProvider.notifier).setThemeMode(
                        pendingDark ? ThemeMode.dark : ThemeMode.light,
                      );
                  Navigator.of(sheetContext).pop();
                  showStitchToast(
                    context,
                    'Appearance saved',
                    icon: Icons.check_circle,
                  );
                },
              ),
            ],
          );
        },
      );
    },
  );
}

/// Opens the Help & feedback bottom sheet.
Future<void> showHelpFeedbackSheet(BuildContext context) async {
  final controller = TextEditingController();
  await _showProfileSheet(
    context: context,
    title: 'Help & feedback',
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final textTheme = Theme.of(sheetContext).textTheme;
      final accent = ProfileStyleTokens.accentSolid(sheetContext);

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Send feedback to Trashly campus team',
            style: textTheme.labelMedium?.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.xs),
          TextField(
            controller: controller,
            maxLines: 3,
            style: textTheme.bodySmall?.copyWith(color: colors.inkPrimary),
            decoration: InputDecoration(
              hintText: 'Tell us what could be better...',
              filled: true,
              fillColor: ProfileStyleTokens.subtleSurface(sheetContext),
              border: OutlineInputBorder(
                borderRadius: AppRadius.inputAll,
                borderSide: BorderSide(color: colors.border, width: 1),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: AppRadius.inputAll,
                borderSide: BorderSide(color: colors.border, width: 1),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: AppRadius.inputAll,
                borderSide: BorderSide(color: accent, width: 1.5),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          ProfileCtaButton(
            label: 'Save & Send',
            onPressed: () => unawaited(() async {
              final container = ProviderScope.containerOf(context, listen: false);
              final error = await container
                  .read(profileProvider.notifier)
                  .submitFeedback(controller.text);
              if (!context.mounted) return;
              if (error != null) {
                showStitchToast(
                  context,
                  error,
                  icon: Icons.error_outline,
                  iconColor: context.trashlyColors.error,
                );
                return;
              }
              Navigator.of(sheetContext).pop();
              showStitchToast(
                context,
                'Feedback sent',
                icon: Icons.check_circle,
              );
            }()),
          ),
        ],
      );
    },
  );
  controller.dispose();
}

/// Opens the `Delete your account?` Stitch confirmation dialog.
Future<bool> showDeleteAccountDialog(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (dialogContext) {
      final colors = dialogContext.trashlyColors;
      final textTheme = Theme.of(dialogContext).textTheme;
      final subtle = ProfileStyleTokens.subtleSurface(dialogContext);

      return Dialog(
        backgroundColor: colors.cardSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.cardXlAll,
          side: BorderSide(color: colors.border, width: 1),
        ),
        insetPadding: const EdgeInsets.all(AppSpacing.md),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: colors.accentRedTint,
                      borderRadius: AppRadius.inputAll,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.warning_amber_rounded,
                      size: 28,
                      color: colors.error,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Delete your account?',
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    color: colors.inkPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'This permanently removes your Trashly profile, match deck, anonymous confessions, and active chats. This action cannot be undone.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                ),
                const SizedBox(height: AppSpacing.lg),
                ProfileCtaButton(
                  label: 'Delete my account',
                  backgroundColor: colors.error,
                  foregroundColor: AppColors.darkInkPrimary,
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                ),
                const SizedBox(height: AppSpacing.xs),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Material(
                    color: subtle,
                    shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.inputAll,
                      side: BorderSide(color: colors.border, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.of(dialogContext).pop(false),
                      borderRadius: AppRadius.inputAll,
                      child: Center(
                        child: Text(
                          'Keep account',
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  return confirmed ?? false;
}
