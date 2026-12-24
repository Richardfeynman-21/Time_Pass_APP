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
    final lifecycle = event.effectiveLifecycle();
    final isCompleted = lifecycle == CampusEventLifecycle.completed;
    final isLive = lifecycle == CampusEventLifecycle.live;
    final dividerColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF0F172A).withValues(alpha: 0.07);

    return CampusGlassSurface(
      radius: 26,
      blurSigma: 0,
      urgentAmber: isPriority && !isCompleted,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 78 x 102 Poster thumbnail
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
                            runSpacing: 5,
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
                                  icon: Icons.star_rounded,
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
                        const SizedBox(width: 2),
                        SizedBox(
                          width: 36,
                          height: 36,
                          child: OverflowBox(
                            maxWidth: AppSpacing.minTouchTarget,
                            maxHeight: AppSpacing.minTouchTarget,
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
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onOpenDetail,
                        borderRadius: AppRadius.mdAll,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            event.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: CampusHubGlassStyle.editorial(
                              fontSize: 18.5,
                              height: 1.2,
                              color: CampusHubGlassStyle.inkPrimary(isDark),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (event.dateLabel.isNotEmpty) ...<Widget>[
                      _EventMetaLine(
                        icon: Icons.calendar_today_rounded,
                        text: event.timeLabel != null
                            ? '${event.dateLabel} · ${event.timeLabel}'
                            : event.dateLabel,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 3),
                    ],
                    _EventMetaLine(
                      icon: switch (event.venueMode) {
                        CampusVenueMode.online => Icons.videocam_outlined,
                        CampusVenueMode.tba => Icons.help_outline_rounded,
                        CampusVenueMode.hybrid => Icons.devices_rounded,
                        CampusVenueMode.physical => Icons.location_on_outlined,
                      },
                      text: switch (event.venueMode) {
                        CampusVenueMode.online =>
                          event.dateLabel.isEmpty ? event.venueTimeLine : 'Online · ${event.venueName}',
                        CampusVenueMode.tba => 'Location TBA',
                        CampusVenueMode.hybrid =>
                          event.dateLabel.isEmpty ? event.venueTimeLine : '${event.venueName} (Hybrid)',
                        CampusVenueMode.physical =>
                          event.dateLabel.isEmpty ? event.venueTimeLine : event.venueName,
                      },
                      isDark: isDark,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, thickness: 1, color: dividerColor),
          const SizedBox(height: 8),
          // Footer: avatar stack + count + action pill
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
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
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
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
      width: 78,
      height: 102,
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

class _EventMetaLine extends StatelessWidget {
  const _EventMetaLine({
    required this.icon,
    required this.text,
    required this.isDark,
  });

  final IconData icon;
  final String text;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Icon(
          icon,
          size: 13,
          color: CampusHubGlassStyle.inkMuted(isDark),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: CampusHubGlassStyle.inkBody(isDark),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.label,
    required this.tone,
    this.icon,
  });

  final String label;
  final _StatusPillTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, Color border, Color fg) = switch (tone) {
      _StatusPillTone.amber => (
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.24)
              : const Color(0xFFFEF3C7),
          isDark
              ? const Color(0xFFFBBF24).withValues(alpha: 0.55)
              : const Color(0xFFD97706).withValues(alpha: 0.50),
          CampusHubGlassStyle.amberText(isDark),
        ),
      _StatusPillTone.crimson => (
          isDark
              ? CampusHubGlassStyle.crimson.withValues(alpha: 0.24)
              : const Color(0xFFFEE2E2),
          isDark
              ? const Color(0xFFFCA5A5).withValues(alpha: 0.50)
              : CampusHubGlassStyle.crimson.withValues(alpha: 0.42),
          CampusHubGlassStyle.crimsonText(isDark),
        ),
      _StatusPillTone.neutral => (
          isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFF0F172A).withValues(alpha: 0.08),
          isDark
              ? Colors.white.withValues(alpha: 0.22)
              : const Color(0xFF0F172A).withValues(alpha: 0.18),
          CampusHubGlassStyle.inkBody(isDark),
        ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 11.5, color: fg),
              const SizedBox(width: 3),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.tabular(
                  TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: fg,
                  ),
                ),
              ),
            ),
          ],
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
    final isCompleted =
        event.effectiveLifecycle() == CampusEventLifecycle.completed;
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
    final lifecycle = event.effectiveLifecycle();
    final isLive = lifecycle == CampusEventLifecycle.live;
    final isCompleted = lifecycle == CampusEventLifecycle.completed;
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
              // Scrim gradient ensuring top badges & bottom typography are sharp
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const <double>[0.0, 0.30, 0.56, 1.0],
                    colors: <Color>[
                      const Color(0xFF07080D).withValues(alpha: 0.62),
                      const Color(0xFF07080D).withValues(alpha: 0.18),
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
                      label: event.organizer,
                      isOfficial: event.isOfficial,
                      isVerified: event.isVerifiedOrganizer,
                      onOverlay: true,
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
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF07080D).withValues(alpha: 0.66),
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.20),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            switch (event.venueMode) {
                              CampusVenueMode.online => Icons.videocam_outlined,
                              CampusVenueMode.tba => Icons.help_outline_rounded,
                              CampusVenueMode.hybrid => Icons.devices_rounded,
                              CampusVenueMode.physical =>
                                Icons.location_on_outlined,
                            },
                            size: 13,
                            color: switch (event.venueMode) {
                              CampusVenueMode.online =>
                                const Color(0xFF7DD3FC),
                              CampusVenueMode.tba => const Color(0xFFFBBF24),
                              _ => const Color(0xFF5EEAD4),
                            },
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              event.venueMode == CampusVenueMode.tba
                                  ? 'Location TBA'
                                  : event.venueTimeLine,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFF1F5F9),
                              ),
                            ),
                          ),
                        ],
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
                            color:
                                const Color(0xFF07080D).withValues(alpha: 0.72),
                            borderRadius: AppRadius.fullAll,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.24),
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
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: AppRadius.fullAll,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.36),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                'Open',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward,
                                size: 14,
                                color: Colors.white,
                              ),
                            ],
                          ),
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
        color: const Color(0xFF07080D).withValues(alpha: 0.78),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.36),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.tabular(
            const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    );
  }
}
