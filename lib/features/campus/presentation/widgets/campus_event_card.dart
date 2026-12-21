import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_cached_image.dart';
import '../../domain/models/campus_models.dart';
import 'campus_event_links.dart';
import 'campus_hub_glass_style.dart';

/// Redesigned liquid-glass official campus event card matching the Official Hub
/// Events HTML design (76x96 poster thumb, Playfair editorial title, verified
/// badge, status tag, local bookmark toggle, avatar stack, and link-backed
/// Register / Details pill).
class CampusEventCard extends StatelessWidget {
  const CampusEventCard({
    super.key,
    required this.event,
    required this.isSaved,
    required this.onToggleSave,
    this.isPriority = false,
    this.onOpenDetail,
  });

  final CampusEvent event;
  final bool isSaved;
  final bool isPriority;
  final VoidCallback onToggleSave;
  final VoidCallback? onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompleted = event.lifecycle == CampusEventLifecycle.completed;
    final isLive = event.lifecycle == CampusEventLifecycle.live;

    return CampusGlassSurface(
      radius: 26,
      blurSigma: 0,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 76 x 96 Poster thumbnail
              GestureDetector(
                onTap: onOpenDetail,
                child: _EventPosterThumbnail(event: event),
              ),
              const SizedBox(width: 14),
              // Details column
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: <Widget>[
                              CampusVerifiedBadge(
                                label: event.organizer,
                                isOfficial: event.isOfficial,
                                isVerified: event.isVerifiedOrganizer,
                                compact: true,
                              ),
                              if (isPriority)
                                const _StatusPill(
                                  label: 'Priority',
                                  tone: _StatusPillTone.amber,
                                ),
                              if (isLive)
                                const CampusLiveBadge(compact: true)
                              else if (isCompleted)
                                const _StatusPill(
                                  label: 'Completed',
                                  tone: _StatusPillTone.neutral,
                                )
                              else if (event.isUpdated)
                                const _StatusPill(
                                  label: 'Updated',
                                  tone: _StatusPillTone.amber,
                                )
                              else if (event.countdownLabel != null)
                                _StatusPill(
                                  label: event.countdownLabel!,
                                  tone: _StatusPillTone.crimson,
                                ),
                            ],
                          ),
                        ),
                        Transform.translate(
                          offset: const Offset(6, -10),
                          child: CampusBookmarkButton(
                            isSaved: isSaved,
                            semanticLabel: isSaved
                                ? 'Saved event'
                                : 'Bookmark event',
                            onTap: () {
                              final willSave = !isSaved;
                              onToggleSave();
                              showStitchToast(
                                context,
                                willSave
                                    ? 'Saved ${event.title}'
                                    : 'Removed from saved',
                                icon: willSave
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                iconColor: willSave
                                    ? CampusHubGlassStyle.crimson
                                    : null,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onOpenDetail,
                        borderRadius: AppRadius.mdAll,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            event.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CampusHubGlassStyle.editorial(
                              fontSize: 19,
                              height: 1.18,
                              color: CampusHubGlassStyle.inkPrimary(isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      event.dateLabel.isNotEmpty
                          ? '${event.dateLabel} · ${event.venueTimeLine}'
                          : event.venueTimeLine,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: CampusHubGlassStyle.inkMuted(isDark),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Footer: avatar stack + count + action pill
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  CampusAvatarStack(seed: event.id),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${event.attendeeCount} ${event.attendeeVerb}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.tabular(
                        TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: CampusHubGlassStyle.inkBody(isDark),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              _EventActionPill(
                event: event,
                onOpenDetail: onOpenDetail,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EventPosterThumbnail extends StatelessWidget {
  const _EventPosterThumbnail({required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasCover = event.coverImageUrl != null;
    final url = event.displayImageUrl;

    return Container(
      width: 76,
      height: 96,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : const Color(0xFF0F172A).withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: url != null
            ? TrashlyCachedImage(
                url: url,
                fit: BoxFit.cover,
                cacheWidth: 240,
                errorBuilder: (_, _, _) => _PosterFallback(
                  icon: hasCover ? Icons.event_outlined : Icons.person_outline,
                  seed: event.id,
                ),
              )
            : _PosterFallback(
                icon: Icons.event_outlined,
                seed: event.id,
              ),
      ),
    );
  }
}

class _PosterFallback extends StatelessWidget {
  const _PosterFallback({
    required this.icon,
    required this.seed,
  });

  final IconData icon;
  final String seed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hash = seed.hashCode.abs();
    final gradients = isDark
        ? const <List<Color>>[
            <Color>[Color(0xFF1E1B4B), Color(0xFF4C0519)],
            <Color>[Color(0xFF0F172A), Color(0xFF134E4A)],
            <Color>[Color(0xFF1E293B), Color(0xFF312E81)],
          ]
        : const <List<Color>>[
            <Color>[Color(0xFFE0E7FF), Color(0xFFFFE4E6)],
            <Color>[Color(0xFFCCFBF1), Color(0xFFE0F2FE)],
            <Color>[Color(0xFFFEF3C7), Color(0xFFE0E7FF)],
          ];
    final colors = gradients[hash % gradients.length];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
      ),
      child: Center(
        child: Icon(
          icon,
          size: 26,
          color: isDark
              ? Colors.white.withValues(alpha: 0.72)
              : const Color(0xFF334155),
        ),
      ),
    );
  }
}

enum _StatusPillTone { amber, crimson, neutral }

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.tone,
  });

  final String label;
  final _StatusPillTone tone;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, Color border, Color fg) = switch (tone) {
      _StatusPillTone.amber => (
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
              : const Color(0xFFFEF3C7),
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
              : const Color(0xFFF59E0B).withValues(alpha: 0.35),
          CampusHubGlassStyle.amberText(isDark),
        ),
      _StatusPillTone.crimson => (
          isDark
              ? CampusHubGlassStyle.crimson.withValues(alpha: 0.18)
              : const Color(0xFFFEE2E2),
          isDark
              ? CampusHubGlassStyle.crimson.withValues(alpha: 0.40)
              : CampusHubGlassStyle.crimson.withValues(alpha: 0.30),
          CampusHubGlassStyle.crimsonText(isDark),
        ),
      _StatusPillTone.neutral => (
          isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFF0F172A).withValues(alpha: 0.06),
          isDark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0xFF0F172A).withValues(alpha: 0.10),
          CampusHubGlassStyle.inkMuted(isDark),
        ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.tabular(
            TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _EventActionPill extends StatelessWidget {
  const _EventActionPill({
    required this.event,
    this.onOpenDetail,
  });

  final CampusEvent event;
  final VoidCallback? onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompleted = event.lifecycle == CampusEventLifecycle.completed;
    final links = event.descriptionLinks;

    if (isCompleted) {
      return Semantics(
        button: true,
        label: 'View recap for ${event.title}',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.fullAll,
            onTap: onOpenDetail,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : const Color(0xFF0F172A).withValues(alpha: 0.06),
                    borderRadius: AppRadius.fullAll,
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFF0F172A).withValues(alpha: 0.10),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'View recap',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: CampusHubGlassStyle.inkMuted(isDark),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (links.isEmpty) {
      return Semantics(
        button: true,
        label: 'View details for ${event.title}',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.fullAll,
            onTap: onOpenDetail,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.07)
                        : const Color(0xFF0F172A).withValues(alpha: 0.06),
                    borderRadius: AppRadius.fullAll,
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : const Color(0xFF0F172A).withValues(alpha: 0.10),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    'Details',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: CampusHubGlassStyle.inkPrimary(isDark),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (event.isWaitlist) {
      return Semantics(
        button: true,
        label: links.length > 1
            ? 'Choose link for waitlist for ${event.title}'
            : 'Join waitlist for ${event.title}',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.fullAll,
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              unawaited(handleCampusEventRegisterTap(context, event));
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: AppSpacing.minTouchTarget,
                minHeight: AppSpacing.minTouchTarget,
              ),
              child: Center(
                widthFactor: 1.0,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                        : const Color(0xFFFEF3C7),
                    borderRadius: AppRadius.fullAll,
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.38),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Waitlist',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CampusHubGlassStyle.amberText(isDark),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.open_in_new,
                        size: 13,
                        color: CampusHubGlassStyle.amberText(isDark),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Semantics(
      button: true,
      label: links.length > 1
          ? 'Choose registration link for ${event.title}'
          : 'Register for ${event.title}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.fullAll,
          onTap: () {
            unawaited(HapticFeedback.selectionClick());
            unawaited(handleCampusEventRegisterTap(context, event));
          },
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: CampusHubGlassStyle.crimson,
                  borderRadius: AppRadius.fullAll,
                  boxShadow: CampusHubGlassStyle.activeCrimsonShadow(isDark),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      'Register',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.open_in_new,
                      size: 13,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-bleed featured poster card shown in the top priority events carousel.
class CampusLivePosterCard extends StatelessWidget {
  const CampusLivePosterCard({
    super.key,
    required this.event,
    required this.width,
    required this.onTap,
    this.isPriority = false,
  });

  final CampusEvent event;
  final double width;
  final VoidCallback onTap;
  final bool isPriority;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isLive = event.lifecycle == CampusEventLifecycle.live;
    final isCompleted = event.lifecycle == CampusEventLifecycle.completed;
    final url = event.displayImageUrl;
    final hasCover = event.coverImageUrl != null;

    return SizedBox(
      width: width,
      height: 316,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(28),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (url != null)
                TrashlyCachedImage(
                  url: url,
                  fit: BoxFit.cover,
                  cacheWidth: 900,
                  errorBuilder: (_, _, _) => _PosterFallback(
                    icon:
                        hasCover ? Icons.event_outlined : Icons.person_outline,
                    seed: event.id,
                  ),
                )
              else
                _PosterFallback(
                  icon: Icons.event_outlined,
                  seed: event.id,
                ),
              // Scrim gradient fading bottom to dark navy
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const <double>[0.0, 0.45, 1.0],
                    colors: <Color>[
                      const Color(0xFF07080D).withValues(alpha: 0.28),
                      const Color(0xFF07080D).withValues(alpha: 0.42),
                      const Color(0xFF07080D).withValues(alpha: 0.94),
                    ],
                  ),
                ),
              ),
              // Border highlight
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.16)
                          : Colors.white.withValues(alpha: 0.55),
                      width: 1,
                    ),
                  ),
                ),
              ),
              // Top badges
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        if (isPriority) const _PriorityOverlayBadge(),
                        if (isLive)
                          const CampusLiveBadge()
                        else if (isCompleted)
                          const _OverlayStatusPill(label: 'Completed')
                        else if (event.countdownLabel != null)
                          _OverlayStatusPill(label: event.countdownLabel!),
                      ],
                    ),
                    CampusVerifiedBadge(
                      label: event.organizerBadgeLabel,
                      isOfficial: event.isOfficial,
                      isVerified: event.isVerifiedOrganizer,
                    ),
                  ],
                ),
              ),
              // Bottom title & CTA
              Positioned(
                bottom: 20,
                left: 20,
                right: 20,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      event.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: CampusHubGlassStyle.editorial(
                        fontSize: 26,
                        height: 1.12,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      event.venueTimeLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFFE2E8F0),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.50),
                            borderRadius: AppRadius.fullAll,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: CampusHubGlassStyle.tealIconDark,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  isLive
                                      ? '${event.attendeeCount} here now'
                                      : '${event.attendeeCount} ${event.attendeeVerb}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.tabular(
                                    const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              'Open',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.arrow_forward,
                              size: 16,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PriorityOverlayBadge extends StatelessWidget {
  const _PriorityOverlayBadge();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: CampusHubGlassStyle.amberRingDark.withValues(alpha: 0.92),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1,
        ),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.star_rounded, size: 13, color: Color(0xFF0F172A)),
            SizedBox(width: 4),
            Text(
              'PRIORITY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.5,
                color: Color(0xFF0F172A),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayStatusPill extends StatelessWidget {
  const _OverlayStatusPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.22),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.tabular(
            const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
