import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/trashly_cached_image.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../domain/models/feed_models.dart';

/// Horizontal carousel of visual campus whispers styled with Stitch `rounded-[20px]`.
class SearchVisualWhispersCarousel extends StatelessWidget {
  const SearchVisualWhispersCarousel({
    super.key,
    required this.items,
    required this.onTapItem,
  });

  final List<VisualWhisperItem> items;
  final ValueChanged<VisualWhisperItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final cardWidth = (viewportWidth * 0.72).clamp(236.0, 280.0);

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
                  'Visual Whispers',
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
                'Snapshots',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(color: colors.inkMuted),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: 108.0 * textScale,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screenMargin,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) {
              final item = items[index];
              return SizedBox(
                width: cardWidth,
                child: TrashlyCard(
                  onTap: () => onTapItem(item),
                  borderRadius: AppRadius.card,
                  backgroundColor: colors.cardSurface,
                  borderColor:
                      isDark ? colors.border : AppColors.lightBorderCard,
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  child: Row(
                    children: <Widget>[
                      _WhisperThumbnail(imageUrl: item.imageUrl),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.titleSmall?.copyWith(
                                color: colors.inkPrimary,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xxs),
                            Text(
                              item.subtitle,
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
              );
            },
          ),
        ),
      ],
    );
  }
}

class _WhisperThumbnail extends StatelessWidget {
  const _WhisperThumbnail({this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final url = imageUrl?.trim();

    Widget fallback() {
      return Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: colors.surfacePill,
          borderRadius: AppRadius.mdAll,
          border: Border.all(color: colors.border, width: 1),
        ),
        child: Icon(
          Icons.photo_camera_outlined,
          size: 24,
          color: colors.inkMuted,
        ),
      );
    }

    if (url == null || url.isEmpty) {
      return fallback();
    }

    return ClipRRect(
      borderRadius: AppRadius.mdAll,
      child: TrashlyCachedImage(
        url: url,
        width: 68,
        height: 68,
        fit: BoxFit.cover,
        cacheWidth: 160,
        errorBuilder: (_, _, _) => fallback(),
      ),
    );
  }
}
