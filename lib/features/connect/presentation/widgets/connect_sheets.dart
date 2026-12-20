import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_action_sheet.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../domain/models/connect_models.dart';
import '../screens/mutual_match_screen.dart';

/// Actions available in the profile card `more_horiz` bottom sheet.
enum ConnectProfileOption {
  hide,
  report,
}

IconData _iconForFilter(ConnectAudienceFilter filter) {
  return switch (filter) {
    ConnectAudienceFilter.verifiedStudents => Icons.verified_outlined,
    ConnectAudienceFilter.nightOwls => Icons.nights_stay_outlined,
    ConnectAudienceFilter.movieAndMusic => Icons.movie_outlined,
    ConnectAudienceFilter.stemAndOutdoors => Icons.explore_outlined,
  };
}

/// Opens the audience filter modal sheet and returns the chosen filter.
Future<ConnectAudienceFilter?> showConnectFilterSheet(
  BuildContext context, {
  required ConnectAudienceFilter currentFilter,
}) {
  return showTrashlySheet<ConnectAudienceFilter>(
    context: context,
    title: 'Filter Campus Profiles',
    subtitle: 'Choose which verified campus circles appear in your deck.',
    builder: (sheetContext) {
      return TrashlyActionSheetContent(
        actions: <TrashlyActionItem>[
          for (final filter in ConnectAudienceFilter.values)
            TrashlyActionItem(
              icon: _iconForFilter(filter),
              label: filter.label,
              subtitle: filter.description,
              tone: filter == currentFilter
                  ? TrashlyActionTone.accent
                  : TrashlyActionTone.neutral,
              isSelected: filter == currentFilter,
              onTap: () => Navigator.of(sheetContext).pop(filter),
            ),
        ],
      );
    },
  );
}

/// Opens the `more_horiz` options bottom sheet for a profile card.
Future<ConnectProfileOption?> showConnectOptionsSheet(
  BuildContext context, {
  required ConnectProfile profile,
}) {
  return showTrashlyActionSheet<ConnectProfileOption>(
    context: context,
    title: 'Profile Options',
    subtitle: profile.handle,
    actions: <TrashlyActionItem>[
      TrashlyActionItem(
        icon: Icons.visibility_off_outlined,
        label: 'Hide Profile',
        subtitle: 'Skip this profile in your deck',
        onTap: () => Navigator.of(context, rootNavigator: true)
            .pop(ConnectProfileOption.hide),
      ),
    ],
    destructiveActions: <TrashlyActionItem>[
      TrashlyActionItem(
        icon: Icons.flag_outlined,
        label: 'Report Profile',
        subtitle: 'Flag for campus moderation',
        tone: TrashlyActionTone.destructive,
        onTap: () => Navigator.of(context, rootNavigator: true)
            .pop(ConnectProfileOption.report),
      ),
    ],
  );
}

/// Opens the full-screen Liquid Glass mutual match celebration screen when
/// both users spark.
Future<void> showMutualMatchSheet(
  BuildContext context, {
  required ConnectProfile profile,
  required VoidCallback onMessagePressed,
}) {
  return showMutualMatchScreen(
    context,
    profile: profile,
    onMessagePressed: onMessagePressed,
  );
}

/// Opens a concise info sheet when Campus Connect is rendered standalone.
Future<void> showConnectPreferencesSheet(BuildContext context) {
  return showTrashlySheet<void>(
    context: context,
    title: 'Connect & Messages',
    showCloseButton: true,
    builder: (sheetContext) {
      final colors = sheetContext.trashlyColors;
      final textTheme = Theme.of(sheetContext).textTheme;

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Mutual likes open private 1-on-1 conversations in the Messages tab. Your handle stays anonymous until both people consent to reveal.',
            style: textTheme.bodyMedium?.copyWith(
              color: colors.inkMuted,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TrashlyButton(
            label: 'Done',
            isExpanded: true,
            onPressed: () => Navigator.of(sheetContext).pop(),
          ),
        ],
      );
    },
  );
}
