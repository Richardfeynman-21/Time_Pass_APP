import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../domain/models/connect_models.dart';

/// Actions available in the profile card `more_horiz` bottom sheet.
enum ConnectProfileOption {
  wave,
  hide,
  report,
}

/// Opens the audience filter modal sheet and returns the chosen filter.
Future<ConnectAudienceFilter?> showConnectFilterSheet(
  BuildContext context, {
  required ConnectAudienceFilter currentFilter,
}) {
  return showModalBottomSheet<ConnectAudienceFilter>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final accentColor =
          isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.borderSubtle,
                    borderRadius: AppRadius.fullAll,
                  ),
                ),
              ),
              Text(
                'Filter Campus Profiles',
                style: AppTypography.plusJakarta(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.inkPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Choose which verified campus circles appear in your deck.',
                style: AppTypography.plusJakarta(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              for (var i = 0;
                  i < ConnectAudienceFilter.values.length;
                  i++) ...<Widget>[
                _FilterOptionTile(
                  filter: ConnectAudienceFilter.values[i],
                  isSelected: ConnectAudienceFilter.values[i] == currentFilter,
                  accentColor: accentColor,
                  onTap: () => Navigator.of(sheetContext)
                      .pop(ConnectAudienceFilter.values[i]),
                ),
                if (i < ConnectAudienceFilter.values.length - 1)
                  const SizedBox(height: AppSpacing.xs),
              ],
              const SizedBox(height: AppSpacing.md),
              TrashlyButton(
                label: 'Cancel',
                variant: TrashlyButtonVariant.ghost,
                isExpanded: true,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens the `more_horiz` options bottom sheet for a profile card.
Future<ConnectProfileOption?> showConnectOptionsSheet(
  BuildContext context, {
  required ConnectProfile profile,
}) {
  return showModalBottomSheet<ConnectProfileOption>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.md),
                  decoration: BoxDecoration(
                    color: colors.borderSubtle,
                    borderRadius: AppRadius.fullAll,
                  ),
                ),
              ),
              Text(
                'Profile Options',
                style: AppTypography.plusJakarta(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: colors.inkPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                profile.handle,
                style: AppTypography.plusJakarta(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              _OptionActionTile(
                icon: Icons.waving_hand_outlined,
                label: 'Send Quick Wave',
                onTap: () =>
                    Navigator.of(sheetContext).pop(ConnectProfileOption.wave),
              ),
              const SizedBox(height: AppSpacing.xs),
              _OptionActionTile(
                icon: Icons.visibility_off_outlined,
                label: 'Hide Profile',
                onTap: () =>
                    Navigator.of(sheetContext).pop(ConnectProfileOption.hide),
              ),
              const SizedBox(height: AppSpacing.xs),
              _OptionActionTile(
                icon: Icons.flag_outlined,
                label: 'Report Profile',
                isDestructive: true,
                onTap: () =>
                    Navigator.of(sheetContext).pop(ConnectProfileOption.report),
              ),
              const SizedBox(height: AppSpacing.md),
              TrashlyButton(
                label: 'Cancel',
                variant: TrashlyButtonVariant.ghost,
                isExpanded: true,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens a mutual match celebration modal sheet when both users spark.
Future<void> showMutualMatchSheet(
  BuildContext context, {
  required ConnectProfile profile,
  required VoidCallback onMessagePressed,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final accent =
          isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpacing.lg),
                  decoration: BoxDecoration(
                    color: colors.borderSubtle,
                    borderRadius: AppRadius.fullAll,
                  ),
                ),
              ),
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkRedTint
                        : AppColors.lightBlueSoft,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkRedTintBorder
                          : const Color(0xFFBFDBFE),
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    profile.emoji,
                    style: const TextStyle(fontSize: 34),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                "It's a Mutual Spark!",
                textAlign: TextAlign.center,
                style: AppTypography.plusJakarta(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: colors.inkPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'You and ${profile.handle} both liked each other. Your real identities stay encrypted until you both decide to reveal.',
                textAlign: TextAlign.center,
                style: AppTypography.plusJakarta(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  height: 1.45,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              TrashlyButton(
                label: 'Message ${profile.handle}',
                leadingIcon: Icons.chat_bubble_outline,
                isExpanded: true,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  onMessagePressed();
                },
              ),
              const SizedBox(height: AppSpacing.sm),
              TrashlyButton(
                label: 'Keep Swiping',
                variant: TrashlyButtonVariant.ghost,
                isExpanded: true,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(Icons.shield_outlined, size: 14, color: accent),
                  const SizedBox(width: 6),
                  Text(
                    'Double-blind anonymity active',
                    style: AppTypography.plusJakarta(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: colors.inkMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens a concise info sheet when Campus Connect is rendered standalone.
Future<void> showConnectPreferencesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final textTheme = Theme.of(sheetContext).textTheme;

      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                'Connect & Messages',
                style: textTheme.titleMedium?.copyWith(
                  color: colors.inkPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Mutual likes open private 1-on-1 conversations in the Messages tab. Your handle stays anonymous until both people consent to reveal.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              TrashlyButton(
                label: 'Done',
                isExpanded: true,
                onPressed: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _FilterOptionTile extends StatelessWidget {
  const _FilterOptionTile({
    required this.filter,
    required this.isSelected,
    required this.accentColor,
    required this.onTap,
  });

  final ConnectAudienceFilter filter;
  final bool isSelected;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSpacing.minTouchTarget,
      ),
      child: Material(
        color: isSelected ? colors.surfaceRecessed : colors.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.inputAll,
          side: BorderSide(
            color: isSelected ? accentColor : colors.border,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.inputAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        filter.label,
                        style: textTheme.labelLarge?.copyWith(
                          color: colors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        filter.description,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  isSelected
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: isSelected ? accentColor : colors.inkMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionActionTile extends StatelessWidget {
  const _OptionActionTile({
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
    final fg = isDestructive ? colors.accentRed : colors.inkPrimary;
    final bg = isDestructive ? colors.accentRedTint : colors.surfaceRecessed;
    final border = isDestructive ? colors.accentRedBorder : colors.border;

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSpacing.minTouchTarget,
      ),
      child: Material(
        color: bg,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.inputAll,
          side: BorderSide(color: border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: AppRadius.inputAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Icon(icon, size: 20, color: fg),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.labelLarge?.copyWith(color: fg),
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
