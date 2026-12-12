import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../domain/models/feed_models.dart';

/// Suggested campus channels list styled with Stitch `rounded-[20px]` tokens.
class SearchChannelsCard extends StatelessWidget {
  const SearchChannelsCard({
    super.key,
    required this.channels,
    required this.onTapChannel,
    required this.onViewAllTags,
  });

  final List<CampusChannel> channels;
  final ValueChanged<CampusChannel> onTapChannel;
  final VoidCallback onViewAllTags;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenMargin),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Suggested Channels & Tags',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleMedium?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TrashlyCard(
            borderRadius: AppRadius.card,
            backgroundColor: colors.cardSurface,
            borderColor: isDark ? colors.border : AppColors.lightBorderCard,
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < channels.length; i++) ...<Widget>[
                  InkWell(
                    onTap: () => onTapChannel(channels[i]),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: AppSpacing.minTouchTarget,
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
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: colors.surfacePill,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                channels[i].emoji,
                                style: const TextStyle(fontSize: 16),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    channels[i].title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall?.copyWith(
                                      color: colors.inkPrimary,
                                    ),
                                  ),
                                  Text(
                                    channels[i].subtitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colors.inkMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: AppSpacing.xs),
                            Icon(
                              Icons.chevron_right,
                              size: 20,
                              color: colors.inkMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (i < channels.length - 1)
                    Divider(height: 1, thickness: 1, color: colors.divider),
                ],
                Divider(height: 1, thickness: 1, color: colors.divider),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: TrashlyButton(
                    label: 'View All Tags',
                    variant: TrashlyButtonVariant.ghost,
                    size: TrashlyButtonSize.compact,
                    isExpanded: true,
                    onPressed: onViewAllTags,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
