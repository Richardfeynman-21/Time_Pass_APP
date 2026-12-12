import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../domain/models/feed_models.dart';

/// Horizontal carousel of ranked trending campus topics styled with Stitch `rounded-[20px]`.
class SearchTrendingCarousel extends StatelessWidget {
  const SearchTrendingCarousel({
    super.key,
    required this.topics,
    required this.onSelectTopic,
  });

  final List<TrendingTopic> topics;
  final ValueChanged<TrendingTopic> onSelectTopic;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = (viewportWidth * 0.68).clamp(220.0, 260.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenMargin,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Trending on Campus',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.titleMedium?.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Past 24h',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(color: colors.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 156.0 * textScale,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            itemCount: topics.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final topic = topics[index];
              return SizedBox(
                width: cardWidth,
                child: TrashlyCard(
                  onTap: () => onSelectTopic(topic),
                  borderRadius: AppRadius.card,
                  backgroundColor: colors.cardSurface,
                  borderColor:
                      isDark ? colors.border : AppColors.lightBorderCard,
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            topic.rank,
                            style: AppTypography.tabular(
                              textTheme.labelLarge ??
                                  const TextStyle(fontSize: 14),
                            ).copyWith(
                              color: topic.isHot
                                  ? (isDark
                                      ? AppColors.darkRose
                                      : colors.primaryAction)
                                  : colors.inkMuted,
                            ),
                          ),
                          const Spacer(),
                          if (topic.isHot)
                            const TrashlyBadge(
                              label: 'Hot',
                              tone: TrashlyBadgeTone.purge,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        topic.hashtag,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.inkPrimary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Expanded(
                        child: Text(
                          topic.summary,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        '${topic.postCount} posts',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          textTheme.labelMedium ?? const TextStyle(fontSize: 12),
                        ).copyWith(color: colors.inkSecondary),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
