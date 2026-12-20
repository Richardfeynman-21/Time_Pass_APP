import 'dart:async' show unawaited;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_cached_image.dart';
import '../../../../core/widgets/trashly_media_viewer.dart';
import '../../domain/models/campus_models.dart';

/// Stitch-styled official campus event card (`rounded-2xl`, `bg-light-surface`/
/// `#111214`, `1px` border, verified badge, and persistent reminder toggle).
class CampusEventCard extends StatelessWidget {
  const CampusEventCard({
    super.key,
    required this.event,
    required this.isReminded,
    required this.onToggleReminder,
  });

  final CampusEvent event;
  final bool isReminded;
  final VoidCallback onToggleReminder;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final displayCount = event.attendeeCount;

    final footerBg =
        isDark ? colors.surfaceRecessed : AppColors.lightSurfaceSubtle;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
        boxShadow: isDark
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: AppColors.lightInkPrimary.withValues(alpha: 0.04),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (event.coverImageUrl != null)
            _CoverEventHeader(event: event)
          else
            _SpeakerEventHeader(event: event),
          const SizedBox(height: AppSpacing.sm),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: isReminded && isDark ? AppColors.darkRedTint : footerBg,
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: isReminded
                    ? (isDark
                        ? AppColors.darkPrimaryAccent
                        : AppColors.lightInkPrimary)
                    : colors.border,
                width: isReminded && !isDark ? 1.5 : 1,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs,
              ),
              child: SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    TrashlyButton(
                      label: isReminded ? 'Reminded' : 'Add Reminder',
                      leadingIcon: isReminded
                          ? Icons.check_circle
                          : Icons.event_available_outlined,
                      variant: isReminded
                          ? TrashlyButtonVariant.primary
                          : TrashlyButtonVariant.subtle,
                      size: TrashlyButtonSize.compact,
                      onPressed: () {
                        final willRemind = !isReminded;
                        onToggleReminder();
                        if (willRemind) {
                          showStitchToast(
                            context,
                            'Reminder set for ${event.title}',
                            icon: Icons.notifications_active,
                            iconColor: isDark
                                ? AppColors.darkRedText
                                : AppColors.lightSurface,
                          );
                        }
                      },
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          event.coverImageUrl != null
                              ? Icons.group_outlined
                              : Icons.how_to_reg_outlined,
                          size: 16,
                          color: colors.inkMuted,
                        ),
                        const SizedBox(width: AppSpacing.xxs),
                        Flexible(
                          child: Text(
                            '$displayCount ${event.attendeeVerb}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.tabular(
                              textTheme.bodySmall ??
                                  const TextStyle(fontSize: 13),
                            ).copyWith(
                              color: colors.inkPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VerifiedOrganizerPill extends StatelessWidget {
  const _VerifiedOrganizerPill({
    required this.label,
    this.icon = Icons.verified,
  });

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkBlueSoft : AppColors.lightBlueSoft,
        borderRadius: AppRadius.fullAll,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 13, color: colors.accentBlue),
            const SizedBox(width: AppSpacing.xxs),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (textTheme.labelSmall ??
                        const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ))
                    .copyWith(
                  color: colors.accentBlue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CoverEventHeader extends StatelessWidget {
  const _CoverEventHeader({required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => unawaited(
            showTrashlyMediaViewer(
              context,
              items: <MediaViewerItem>[
                MediaViewerItem.network(
                  event.coverImageUrl!,
                  caption: event.title,
                ),
              ],
            ),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.mdAll,
            child: SizedBox(
              height: 144,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  TrashlyCachedImage(
                    url: event.coverImageUrl!,
                    fit: BoxFit.cover,
                    cacheWidth: 800,
                    errorBuilder: (context, error, stackTrace) {
                      return const _EventMediaFallback(
                        icon: Icons.event_outlined,
                      );
                    },
                  ),
                  Positioned(
                    top: AppSpacing.sm,
                    left: AppSpacing.sm,
                    child: _VerifiedOrganizerPill(
                      label: event.organizer,
                      icon: Icons.verified,
                    ),
                  ),
                  if (event.statusLabel != null)
                    Positioned(
                      bottom: AppSpacing.sm,
                      right: AppSpacing.sm,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: (isDark
                                  ? AppColors.darkCardSurface
                                  : AppColors.lightSurface)
                              .withValues(alpha: 0.92),
                          borderRadius: AppRadius.fullAll,
                          border: Border.all(color: colors.border, width: 1),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: AppSpacing.xxs,
                          ),
                          child: Text(
                            event.statusLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (textTheme.labelSmall ??
                                    const TextStyle(fontSize: 11))
                                .copyWith(
                              color: colors.inkPrimary,
                              fontWeight: FontWeight.w600,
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
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                event.categoryTag.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (textTheme.labelSmall ?? const TextStyle(fontSize: 11))
                    .copyWith(
                  color: colors.accentBlue,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              event.dateLabel,
              style: textTheme.bodySmall?.copyWith(
                color: colors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          event.title,
          style: textTheme.titleMedium?.copyWith(
            color: colors.inkPrimary,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.17,
          ),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                Icons.location_on_outlined,
                size: 16,
                color: colors.inkMuted,
              ),
            ),
            const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: Text(
                event.venueTimeLine,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _SpeakerEventHeader extends StatelessWidget {
  const _SpeakerEventHeader({required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: _VerifiedOrganizerPill(
                label: event.organizer,
                icon: Icons.verified,
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Text(
              event.dateLabel,
              style: textTheme.bodySmall?.copyWith(
                color: colors.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    event.title,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.inkPrimary,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.17,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Icon(
                          Icons.apartment_outlined,
                          size: 16,
                          color: colors.inkMuted,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs),
                      Expanded(
                        child: Text(
                          event.venueTimeLine,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall
                              ?.copyWith(color: colors.inkMuted),
                        ),
                      ),
                    ],
                  ),
                  if (event.subtitle != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      event.subtitle!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style:
                          textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                    ),
                  ],
                ],
              ),
            ),
            if (event.headshotUrl != null) ...<Widget>[
              const SizedBox(width: AppSpacing.sm),
              ClipRRect(
                borderRadius: AppRadius.mdAll,
                child: SizedBox.square(
                  dimension: 56,
                  child: TrashlyCachedImage(
                    url: event.headshotUrl!,
                    fit: BoxFit.cover,
                    cacheWidth: 168,
                    errorBuilder: (context, error, stackTrace) {
                      return const _EventMediaFallback(
                        icon: Icons.person_outline,
                      );
                    },
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _EventMediaFallback extends StatelessWidget {
  const _EventMediaFallback({required this.icon});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceRecessed,
        border: Border.all(color: colors.borderSubtle, width: 1),
        borderRadius: AppRadius.mdAll,
      ),
      child: Center(
        child: Icon(
          icon,
          size: 28,
          color: colors.inkMuted,
        ),
      ),
    );
  }
}
