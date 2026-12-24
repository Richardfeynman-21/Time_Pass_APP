import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_cached_image.dart';
import '../../../campus_map/presentation/providers/campus_map_provider.dart';
import '../../../campus_map/presentation/widgets/campus_map_viewport.dart';
import '../../domain/models/campus_models.dart';
import '../providers/campus_provider.dart';
import '../widgets/campus_event_links.dart';
import '../widgets/campus_hub_glass_style.dart';

/// Redesigned Official Hub Event Detail screen (`/campus/events/:id`).
///
/// Features a full-bleed hero poster, live status/attendance strip, official
/// release note with updates timeline, schedule timeline, stylized offline
/// campus venue map preview, anonymous thread chat with inline quick reply,
/// and a floating sticky Register / Bookmark action bar.
class EventDetailScreen extends ConsumerStatefulWidget {
  const EventDetailScreen({
    super.key,
    required this.eventId,
  });

  final String eventId;

  @override
  ConsumerState<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends ConsumerState<EventDetailScreen> {
  final TextEditingController _replyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(campusProvider.notifier).ensureLoaded());
    });
  }

  @override
  void dispose() {
    _replyController.dispose();
    super.dispose();
  }

  void _handleBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (router != null) {
      router.go(AppRoutes.campus);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  void _submitReply(CampusEvent event, [TextEditingController? controller]) {
    if (ref.read(sessionProvider).isGenderMissing) {
      showStitchToast(
        context,
        'Account gender is required to post. View-only mode is active.',
        icon: Icons.visibility_outlined,
      );
      return;
    }
    final activeController = controller ?? _replyController;
    final text = activeController.text.trim();
    if (text.isEmpty) return;
    unawaited(HapticFeedback.lightImpact());
    ref.read(campusProvider.notifier).addEventThreadReply(
          eventId: event.id,
          body: text,
        );
    activeController.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(campusProvider);
    final notifier = ref.read(campusProvider.notifier);

    final event = state.events.cast<CampusEvent?>().firstWhere(
          (e) => e != null && e.id == widget.eventId,
          orElse: () => state.savedEvents[widget.eventId],
        );

    if (event == null) {
      return Scaffold(
        backgroundColor: CampusHubGlassStyle.canvasColor(isDark),
        body: Stack(
          children: <Widget>[
            const Positioned.fill(child: CampusHubAmbientBackdrop()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _FrostedCircleIconButton(
                      icon: Icons.arrow_back,
                      semanticLabel: 'Back to Events',
                      onTap: _handleBack,
                    ),
                    Expanded(
                      child: Center(
                        child: CampusGlassSurface(
                          radius: 28,
                          blurSigma: 0,
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.event_busy_outlined,
                                size: 36,
                                color: CampusHubGlassStyle.inkMuted(isDark),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Event not found',
                                style: CampusHubGlassStyle.editorial(
                                  fontSize: 22,
                                  color: CampusHubGlassStyle.inkPrimary(isDark),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'This announcement may have been removed or is still loading.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: CampusHubGlassStyle.inkMuted(isDark),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isSaved = state.isEventSaved(event.id);
    final isLive = event.lifecycle == CampusEventLifecycle.live;
    final isCompleted = event.lifecycle == CampusEventLifecycle.completed;
    final hasLinks = event.descriptionLinks.isNotEmpty;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final canvasColor = CampusHubGlassStyle.canvasColor(isDark);

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: canvasColor,
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: CampusHubAmbientBackdrop()),
          SingleChildScrollView(
            padding: EdgeInsets.only(bottom: 108 + bottomInset),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _EventHeroHeader(
                      event: event,
                      isSaved: isSaved,
                      onBack: _handleBack,
                      onToggleBookmark: () {
                        final willSave = !isSaved;
                        unawaited(notifier.toggleSavedEvent(event));
                        showStitchToast(
                          context,
                          willSave
                              ? 'Saved ${event.title}'
                              : 'Removed from saved',
                          icon: willSave
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          iconColor:
                              willSave ? CampusHubGlassStyle.crimson : null,
                        );
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          // Live / Attendance Strip
                          CampusGlassSurface(
                            radius: 18,
                            blurSigma: 0,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Flexible(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      if (isLive)
                                        const CampusLiveDot()
                                      else
                                        Container(
                                          width: 8,
                                          height: 8,
                                          decoration: BoxDecoration(
                                            color: isCompleted
                                                ? CampusHubGlassStyle.inkMuted(
                                                    isDark,
                                                  )
                                                : CampusHubGlassStyle.tealIcon(
                                                    isDark,
                                                  ),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      const SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          isLive
                                              ? 'Happening now'
                                              : isCompleted
                                                  ? 'Event completed'
                                                  : (event.countdownLabel ??
                                                      event.statusLabel ??
                                                      'Upcoming'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTypography.tabular(
                                            TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color:
                                                  CampusHubGlassStyle.inkPrimary(
                                                isDark,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    CampusAvatarStack(seed: event.id),
                                    const SizedBox(width: 8),
                                    Text(
                                      '${event.attendeeCount} ${event.attendeeVerb}',
                                      style: AppTypography.tabular(
                                        TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          color: CampusHubGlassStyle.inkBody(
                                            isDark,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Official Release Note + Updates Timeline
                          _ReleaseNoteCard(event: event),
                          const SizedBox(height: 16),

                          // Schedule Timeline
                          if (event.schedule.isNotEmpty) ...<Widget>[
                            _ScheduleCard(schedule: event.schedule),
                            const SizedBox(height: 16),
                          ],

                          // Venue Map Preview
                          _VenueMapCard(event: event),
                          const SizedBox(height: 16),

                          // Anonymous Thread Chat
                          _ThreadChatCard(
                            event: event,
                            replyController: _replyController,
                            onSendReply: () => _submitReply(event),
                            onOpenFullThread: () => unawaited(
                              _showFullThreadSheet(
                                context: context,
                                eventId: event.id,
                                onSendReply: (ctrl) =>
                                    _submitReply(event, ctrl),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Floating Sticky Bottom Action Bar
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + bottomInset,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: CampusGlassSurface(
                  radius: 999,
                  elevated: true,
                  blurSigma: 14,
                  padding: const EdgeInsets.all(8),
                  child: Row(
                    children: <Widget>[
                      Semantics(
                        button: true,
                        toggled: isSaved,
                        label: isSaved ? 'Saved event' : 'Save event',
                        child: Material(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFF0F172A).withValues(alpha: 0.05),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              unawaited(HapticFeedback.selectionClick());
                              final willSave = !isSaved;
                              unawaited(notifier.toggleSavedEvent(event));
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
                            child: SizedBox(
                              width: 48,
                              height: 48,
                              child: Icon(
                                isSaved
                                    ? Icons.bookmark
                                    : Icons.bookmark_border,
                                size: 21,
                                color: isSaved
                                    ? CampusHubGlassStyle.crimson
                                    : CampusHubGlassStyle.inkPrimary(isDark),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _StickyPrimaryCta(
                          event: event,
                          hasLinks: hasLinks,
                          onTap: isCompleted
                              ? null
                              : () {
                                  unawaited(HapticFeedback.selectionClick());
                                  unawaited(
                                    handleCampusEventRegisterTap(
                                      context,
                                      event,
                                    ),
                                  );
                                },
                        ),
                      ),
                    ],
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

class _EventHeroHeader extends StatelessWidget {
  const _EventHeroHeader({
    required this.event,
    required this.isSaved,
    required this.onBack,
    required this.onToggleBookmark,
  });

  final CampusEvent event;
  final bool isSaved;
  final VoidCallback onBack;
  final VoidCallback onToggleBookmark;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = CampusHubGlassStyle.canvasColor(isDark);
    final url = event.displayImageUrl;
    final topPad = MediaQuery.paddingOf(context).top;

    return SizedBox(
      height: 360 + topPad,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          if (url != null)
            TrashlyCachedImage(
              url: url,
              fit: BoxFit.cover,
              cacheWidth: 1080,
              errorBuilder: (_, _, _) => _HeroFallback(seed: event.id),
            )
          else
            _HeroFallback(seed: event.id),
          // Seamless fade into canvas
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const <double>[0.0, 0.42, 1.0],
                colors: <Color>[
                  const Color(0xFF07080D).withValues(alpha: 0.42),
                  const Color(0xFF07080D).withValues(alpha: 0.35),
                  canvasColor,
                ],
              ),
            ),
          ),
          // Top floating controls
          Positioned(
            top: topPad + 12,
            left: 16,
            right: 16,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                _FrostedCircleIconButton(
                  icon: Icons.arrow_back,
                  semanticLabel: 'Back to Events',
                  onTap: onBack,
                ),
                CampusBookmarkButton(
                  isSaved: isSaved,
                  frostedBackground: true,
                  semanticLabel:
                      isSaved ? 'Remove saved event' : 'Save event',
                  onTap: onToggleBookmark,
                ),
              ],
            ),
          ),
          // Bottom editorial title & metadata chips
          Positioned(
            bottom: 20,
            left: 16,
            right: 16,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  event.title,
                  style: CampusHubGlassStyle.editorial(
                    fontSize: 32,
                    height: 1.08,
                    letterSpacing: -0.48,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    if (event.dateLabel.isNotEmpty)
                      _HeroMetaChip(
                        icon: Icons.calendar_today_outlined,
                        iconColor: CampusHubGlassStyle.crimson,
                        label: event.dateLabel,
                      ),
                    if (event.timeLabel != null)
                      _HeroMetaChip(
                        icon: Icons.schedule,
                        iconColor: CampusHubGlassStyle.crimson,
                        label: event.timeLabel!,
                      ),
                    _HeroMetaChip(
                      icon: Icons.location_on_outlined,
                      iconColor: CampusHubGlassStyle.tealIcon(isDark),
                      label: event.venueName,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroFallback extends StatelessWidget {
  const _HeroFallback({required this.seed});

  final String seed;

  @override
  Widget build(BuildContext context) {
    final hash = seed.hashCode.abs();
    const palettes = <List<Color>>[
      <Color>[Color(0xFF1E1B4B), Color(0xFF4C0519), Color(0xFF07080D)],
      <Color>[Color(0xFF0F172A), Color(0xFF115E59), Color(0xFF07080D)],
      <Color>[Color(0xFF312E81), Color(0xFF1E293B), Color(0xFF07080D)],
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: palettes[hash % palettes.length],
        ),
      ),
    );
  }
}

class _FrostedCircleIconButton extends StatelessWidget {
  const _FrostedCircleIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: AppRadius.fullAll,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1,
                  ),
                ),
                child: Icon(icon, size: 19, color: Colors.white),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroMetaChip extends StatelessWidget {
  const _HeroMetaChip({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.10)
            : Colors.white.withValues(alpha: 0.85),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.16)
              : const Color(0xFF0F172A).withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: iconColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: CampusHubGlassStyle.inkPrimary(isDark),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReleaseNoteCard extends StatelessWidget {
  const _ReleaseNoteCard({required this.event});

  final CampusEvent event;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return CampusGlassSurface(
      radius: 24,
      blurSigma: 0,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              Text(
                'Official release note',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: CampusHubGlassStyle.inkPrimary(isDark),
                ),
              ),
              if (event.releaseNoteAge != null)
                Text(
                  event.releaseNoteAge!,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: CampusHubGlassStyle.inkMuted(isDark),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                event.organizer,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CampusHubGlassStyle.subtleInk(isDark),
                ),
              ),
              CampusVerifiedBadge(
                label: event.organizer,
                isOfficial: event.isOfficial,
                isVerified: event.isVerifiedOrganizer,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 12),
          CampusLinkedText(
            text: event.releaseNote ??
                event.subtitle ??
                'Official announcement verified by campus administration.',
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              color: CampusHubGlassStyle.inkBody(isDark),
            ),
          ),
          if (event.updates.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Divider(
              height: 1,
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFF0F172A).withValues(alpha: 0.08),
            ),
            const SizedBox(height: 12),
            Text(
              'UPDATES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.9,
                color: CampusHubGlassStyle.inkMuted(isDark),
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < event.updates.length; i++) ...<Widget>[
              _UpdateTimelineEntry(update: event.updates[i]),
              if (i < event.updates.length - 1) const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }
}

class _UpdateTimelineEntry extends StatelessWidget {
  const _UpdateTimelineEntry({required this.update});

  final CampusEventUpdate update;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tagLower = update.tag.toLowerCase();
    final (Color bg, Color border, Color fg) = tagLower == 'rescheduled'
        ? (
            isDark
                ? const Color(0xFF8B5CF6).withValues(alpha: 0.15)
                : const Color(0xFFEDE9FE),
            isDark
                ? const Color(0xFF8B5CF6).withValues(alpha: 0.35)
                : const Color(0xFF8B5CF6).withValues(alpha: 0.30),
            CampusHubGlassStyle.violetText(isDark),
          )
        : tagLower == 'new'
            ? (
                isDark
                    ? const Color(0xFF14B8A6).withValues(alpha: 0.15)
                    : const Color(0xFFCCFBF1),
                isDark
                    ? const Color(0xFF2DD4BF).withValues(alpha: 0.35)
                    : const Color(0xFF14B8A6).withValues(alpha: 0.35),
                CampusHubGlassStyle.tealText(isDark),
              )
            : (
                isDark
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                    : const Color(0xFFFEF3C7),
                isDark
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                    : const Color(0xFFF59E0B).withValues(alpha: 0.35),
                CampusHubGlassStyle.amberText(isDark),
              );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          margin: const EdgeInsets.only(top: 2),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppRadius.fullAll,
            border: Border.all(color: border, width: 1),
          ),
          child: Text(
            update.tag,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (update.oldValue != null && update.newValue != null)
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      color: CampusHubGlassStyle.inkPrimary(isDark),
                    ),
                    children: <TextSpan>[
                      TextSpan(
                        text: '${update.fieldLabel ?? 'Updated'}: ',
                      ),
                      TextSpan(
                        text: update.oldValue,
                        style: TextStyle(
                          decoration: TextDecoration.lineThrough,
                          color: CampusHubGlassStyle.inkMuted(isDark),
                        ),
                      ),
                      const TextSpan(text: ' to '),
                      TextSpan(
                        text: update.newValue,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: fg,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Text(
                  update.message,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.35,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
              if (update.timestamp.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Text(
                  update.timestamp,
                  style: TextStyle(
                    fontSize: 11,
                    color: CampusHubGlassStyle.inkMuted(isDark),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _ScheduleCard extends StatelessWidget {
  const _ScheduleCard({required this.schedule});

  final List<CampusEventScheduleItem> schedule;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dotColors = <Color>[
      CampusHubGlassStyle.crimson,
      CampusHubGlassStyle.tealIcon(isDark),
      CampusHubGlassStyle.indigo,
    ];
    final timeColors = <Color>[
      isDark ? const Color(0xFFF87171) : const Color(0xFFB91C1C),
      CampusHubGlassStyle.tealText(isDark),
      isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4338CA),
    ];

    return CampusGlassSurface(
      radius: 24,
      blurSigma: 0,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Schedule',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: CampusHubGlassStyle.inkPrimary(isDark),
            ),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : const Color(0xFF0F172A).withValues(alpha: 0.12),
                  width: 1,
                ),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.only(left: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (var i = 0; i < schedule.length; i++) ...<Widget>[
                    Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        Positioned(
                          left: -21.5,
                          top: 4,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: dotColors[i % dotColors.length],
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: CampusHubGlassStyle.canvasColor(isDark),
                                width: 2,
                              ),
                            ),
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              schedule[i].time,
                              style: AppTypography.tabular(
                                TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: timeColors[i % timeColors.length],
                                ),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              schedule[i].title,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: CampusHubGlassStyle.inkPrimary(isDark),
                              ),
                            ),
                            if (schedule[i].speaker.isNotEmpty)
                              Text(
                                schedule[i].speaker,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: CampusHubGlassStyle.inkMuted(isDark),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (i < schedule.length - 1) const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VenueMapCard extends ConsumerStatefulWidget {
  const _VenueMapCard({required this.event});

  final CampusEvent event;

  @override
  ConsumerState<_VenueMapCard> createState() => _VenueMapCardState();
}

class _VenueMapCardState extends ConsumerState<_VenueMapCard> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.event.isPhysicalLocation) return;
      unawaited(
        ref.read(campusMapControllerProvider.notifier).ensureInitialized(),
      );
    });
  }

  void _openDirections({String? resolvedVenueId}) {
    final event = widget.event;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    unawaited(HapticFeedback.selectionClick());
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(
        router.push(
          AppRoutes.campusMapPath(
            venueId: resolvedVenueId ?? event.venueName,
            eventTitle: event.title,
          ),
        ),
      );
    } else {
      showStitchToast(
        context,
        'Directions pinned to ${event.venueName}',
        icon: Icons.directions_walk,
        iconColor: CampusHubGlassStyle.tealIcon(isDark),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final venueMode = event.venueMode;
    final isOnline = venueMode == CampusVenueMode.online;
    final isTba = venueMode == CampusVenueMode.tba;
    final isHybrid = venueMode == CampusVenueMode.hybrid;

    if (isOnline || isTba) {
      final accent = isOnline
          ? CampusHubGlassStyle.skyIcon(isDark)
          : CampusHubGlassStyle.amberText(isDark);
      final links = event.descriptionLinks;
      return CampusGlassSurface(
        radius: 24,
        blurSigma: 0,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.16 : 0.12),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                ),
              ),
              child: Icon(
                isOnline ? Icons.videocam_outlined : Icons.schedule_rounded,
                color: accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isOnline ? 'Online event' : 'Location TBA',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: CampusHubGlassStyle.inkPrimary(isDark),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isOnline
                        ? event.venueName
                        : 'Venue will be announced soon.',
                    style: TextStyle(
                      fontSize: 12,
                      color: CampusHubGlassStyle.inkMuted(isDark),
                    ),
                  ),
                ],
              ),
            ),
            if (isOnline && links.isNotEmpty) ...<Widget>[
              const SizedBox(width: 8),
              Material(
                color: accent.withValues(alpha: isDark ? 0.18 : 0.14),
                borderRadius: AppRadius.fullAll,
                child: InkWell(
                  borderRadius: AppRadius.fullAll,
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    unawaited(handleCampusEventRegisterTap(context, event));
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(
                        color: accent.withValues(alpha: 0.40),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Join link',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.open_in_new, size: 13, color: accent),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    final mapState = ref.watch(campusMapControllerProvider);
    final matchedVenue =
        mapState.findVenue(event.venueName) ?? mapState.findVenue(event.title);
    final hasLocalMap = mapState.hasLocalMap && mapState.localManifest != null;

    return CampusGlassSurface(
      radius: 24,
      blurSigma: 0,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            event.venueName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: CampusHubGlassStyle.inkPrimary(isDark),
                            ),
                          ),
                        ),
                        if (isHybrid) ...<Widget>[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: CampusHubGlassStyle.skyIcon(isDark)
                                  .withValues(alpha: 0.14),
                              borderRadius: AppRadius.fullAll,
                              border: Border.all(
                                color: CampusHubGlassStyle.skyIcon(isDark)
                                    .withValues(alpha: 0.40),
                              ),
                            ),
                            child: Text(
                              'Hybrid',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: CampusHubGlassStyle.skyIcon(isDark),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      event.venueNote ?? 'NIT Warangal Campus',
                      style: TextStyle(
                        fontSize: 12,
                        color: CampusHubGlassStyle.inkMuted(isDark),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.10)
                    : const Color(0xFF0F172A).withValues(alpha: 0.06),
                borderRadius: AppRadius.fullAll,
                child: InkWell(
                  borderRadius: AppRadius.fullAll,
                  onTap: () => _openDirections(
                    resolvedVenueId: matchedVenue?.venueId,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.15)
                            : const Color(0xFF0F172A).withValues(alpha: 0.10),
                      ),
                    ),
                    child: Text(
                      'Get directions',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: CampusHubGlassStyle.inkPrimary(isDark),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => _openDirections(
                resolvedVenueId: matchedVenue?.venueId,
              ),
              child: Container(
                height: 148,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0D111E)
                      : const Color(0xFFEFF3F8),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : const Color(0xFF0F172A).withValues(alpha: 0.08),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(17),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      if (hasLocalMap)
                        CampusMapViewport(
                          manifest: mapState.localManifest!,
                          venues: mapState.venues,
                          highlightedVenue: matchedVenue,
                          is3dEnabled: true,
                          interactive: false,
                          showLabels: false,
                          initialZoom: matchedVenue != null ? 16.8 : 15.6,
                        )
                      else
                        DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: isDark
                                  ? const <Color>[
                                      Color(0xFF0F172A),
                                      Color(0xFF172554),
                                    ]
                                  : const <Color>[
                                      Color(0xFFEFF6FF),
                                      Color(0xFFE2E8F0),
                                    ],
                            ),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  width: 44,
                                  height: 44,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF1A73E8)
                                        .withValues(alpha: 0.16),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.map_rounded,
                                    color: Color(0xFF1A73E8),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Open Offline Campus Map',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        CampusHubGlassStyle.inkPrimary(isDark),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Tap to download & start walking directions',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: CampusHubGlassStyle.inkMuted(isDark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      if (hasLocalMap)
                        IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const <double>[0.55, 1.0],
                                colors: <Color>[
                                  Colors.transparent,
                                  const Color(0xFF07080D)
                                      .withValues(alpha: 0.58),
                                ],
                              ),
                            ),
                          ),
                        ),
                      if (hasLocalMap && matchedVenue != null)
                        Positioned(
                          top: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF07080D)
                                  .withValues(alpha: 0.78),
                              borderRadius: AppRadius.fullAll,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const Icon(
                                  Icons.place_rounded,
                                  size: 12,
                                  color: Color(0xFF5EEAD4),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  matchedVenue.name,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      Positioned(
                        bottom: 10,
                        right: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0xFF1A73E8),
                            borderRadius: AppRadius.fullAll,
                            boxShadow: <BoxShadow>[
                              BoxShadow(
                                color: Color(0x44000000),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.navigation_rounded,
                                size: 12,
                                color: Colors.white,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'Navigate',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (event.walkNote != null)
                        Positioned(
                          bottom: 10,
                          left: 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.black.withValues(alpha: 0.72)
                                  : Colors.white.withValues(alpha: 0.92),
                              borderRadius: AppRadius.fullAll,
                            ),
                            child: Text(
                              event.walkNote!,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: CampusHubGlassStyle.inkBody(isDark),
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
        ],
      ),
    );
  }
}

class _ThreadChatCard extends StatelessWidget {
  const _ThreadChatCard({
    required this.event,
    required this.replyController,
    required this.onSendReply,
    required this.onOpenFullThread,
  });

  final CampusEvent event;
  final TextEditingController replyController;
  final VoidCallback onSendReply;
  final VoidCallback onOpenFullThread;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeCount =
        event.activeThreadCount > 0 ? event.activeThreadCount : 12;

    return CampusGlassSurface(
      radius: 24,
      blurSigma: 0,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: <Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(
                    'Thread chat',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: CampusHubGlassStyle.inkPrimary(isDark),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2.5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.07)
                          : const Color(0xFF0F172A).withValues(alpha: 0.05),
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : const Color(0xFF0F172A).withValues(alpha: 0.08),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: CampusHubGlassStyle.tealIcon(isDark),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '$activeCount active',
                          style: AppTypography.tabular(
                            TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: CampusHubGlassStyle.inkBody(isDark),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: onOpenFullThread,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: const Size(48, 48),
                ),
                child: Text(
                  'Open full',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark
                        ? const Color(0xFFF87171)
                        : CampusHubGlassStyle.crimson,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (event.threadMessages.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'Start the anonymous conversation about this event.',
                style: TextStyle(
                  fontSize: 13,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
              ),
            )
          else
            for (var i = 0; i < event.threadMessages.length; i++) ...<Widget>[
              _ThreadMessageItem(message: event.threadMessages[i]),
              if (i < event.threadMessages.length - 1)
                const SizedBox(height: 12),
            ],
          const SizedBox(height: 14),
          _InlineReplyComposer(
            controller: replyController,
            onSend: onSendReply,
          ),
        ],
      ),
    );
  }
}

class _ThreadMessageItem extends StatelessWidget {
  const _ThreadMessageItem({required this.message});

  final CampusEventThreadMessage message;

  Color _accentForHandle(String handle) {
    final hash = handle.hashCode.abs();
    const colors = <Color>[
      CampusHubGlassStyle.crimson,
      CampusHubGlassStyle.indigo,
      Color(0xFF14B8A6),
      Color(0xFFF59E0B),
    ];
    return colors[hash % colors.length];
  }

  String _initials(String handle) {
    final clean = handle.trim();
    if (clean.isEmpty) return 'AN';
    final upper = clean.replaceAll(RegExp(r'[^A-Za-z]'), '');
    if (upper.length >= 2) return upper.substring(0, 2).toUpperCase();
    return upper.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accentForHandle(message.handle);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(top: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: isDark ? 0.20 : 0.14),
                shape: BoxShape.circle,
                border: Border.all(
                  color: accent.withValues(alpha: 0.35),
                  width: 1,
                ),
              ),
              child: Text(
                _initials(message.handle),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : accent,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        message.handle,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CampusHubGlassStyle.inkPrimary(isDark),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '· ${message.timeAgo}',
                        style: TextStyle(
                          fontSize: 11,
                          color: CampusHubGlassStyle.inkMuted(isDark),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message.body,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.38,
                      color: CampusHubGlassStyle.inkBody(isDark),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (message.replies.isNotEmpty) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            margin: const EdgeInsets.only(left: 14),
            padding: const EdgeInsets.only(left: 14),
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : const Color(0xFF0F172A).withValues(alpha: 0.12),
                  width: 1,
                ),
              ),
            ),
            child: Column(
              children: <Widget>[
                for (var i = 0; i < message.replies.length; i++) ...<Widget>[
                  _ThreadMessageItem(message: message.replies[i]),
                  if (i < message.replies.length - 1) const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _InlineReplyComposer extends StatelessWidget {
  const _InlineReplyComposer({
    required this.controller,
    required this.onSend,
  });

  final TextEditingController controller;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: <Widget>[
        Expanded(
          child: SizedBox(
            height: 40,
            child: TextField(
              controller: controller,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => onSend(),
              style: TextStyle(
                fontSize: 12.5,
                color: CampusHubGlassStyle.inkPrimary(isDark),
              ),
              decoration: InputDecoration(
                hintText: 'Reply in thread anonymously…',
                hintStyle: TextStyle(
                  fontSize: 12,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
                filled: true,
                fillColor: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFF0F172A).withValues(alpha: 0.04),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadius.fullAll,
                  borderSide: BorderSide(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : const Color(0xFF0F172A).withValues(alpha: 0.10),
                  ),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadius.fullAll,
                  borderSide: BorderSide(
                    color: CampusHubGlassStyle.crimson.withValues(alpha: 0.65),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Semantics(
          button: true,
          label: 'Send reply',
          child: Material(
            color: CampusHubGlassStyle.crimson,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onSend,
              child: const SizedBox(
                width: 40,
                height: 40,
                child: Icon(
                  Icons.arrow_upward,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StickyPrimaryCta extends StatelessWidget {
  const _StickyPrimaryCta({
    required this.event,
    required this.hasLinks,
    required this.onTap,
  });

  final CampusEvent event;
  final bool hasLinks;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompleted = event.lifecycle == CampusEventLifecycle.completed;

    final Color bg;
    final Color fg;
    final String label;
    final IconData icon;

    if (isCompleted) {
      bg = isDark
          ? Colors.white.withValues(alpha: 0.10)
          : const Color(0xFF0F172A).withValues(alpha: 0.08);
      fg = CampusHubGlassStyle.inkMuted(isDark);
      label = 'Event ended';
      icon = Icons.check_circle_outline;
    } else if (!hasLinks) {
      bg = isDark
          ? Colors.white.withValues(alpha: 0.10)
          : const Color(0xFF0F172A).withValues(alpha: 0.08);
      fg = CampusHubGlassStyle.inkMuted(isDark);
      label = 'No link available';
      icon = Icons.link_off;
    } else if (event.isWaitlist) {
      bg = const Color(0xFFF59E0B);
      fg = const Color(0xFF0F172A);
      label = 'Join waitlist';
      icon = Icons.open_in_new;
    } else {
      bg = CampusHubGlassStyle.crimson;
      fg = Colors.white;
      label = 'Register';
      icon = Icons.open_in_new;
    }

    return Material(
      color: bg,
      borderRadius: AppRadius.fullAll,
      child: InkWell(
        borderRadius: AppRadius.fullAll,
        onTap: onTap,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.fullAll,
            boxShadow: (!isCompleted && hasLinks && !event.isWaitlist)
                ? CampusHubGlassStyle.activeCrimsonShadow(isDark)
                : null,
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Icon(icon, size: 17, color: fg),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showFullThreadSheet({
  required BuildContext context,
  required String eventId,
  required ValueChanged<TextEditingController> onSendReply,
}) {
  final modalController = TextEditingController();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final bottomInset = MediaQuery.viewInsetsOf(sheetContext).bottom;

      return Consumer(
        builder: (context, ref, _) {
          final event = ref
              .watch(campusProvider)
              .events
              .cast<CampusEvent?>()
              .firstWhere(
                (e) => e != null && e.id == eventId,
                orElse: () => null,
              );
          if (event == null) return const SizedBox.shrink();

          return SafeArea(
            top: false,
            child: Container(
              height: MediaQuery.sizeOf(sheetContext).height * 0.72,
              margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
              padding: EdgeInsets.fromLTRB(18, 12, 18, 14 + bottomInset),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E111C)
                    : const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.14)
                      : const Color(0xFF0F172A).withValues(alpha: 0.08),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.2)
                            : const Color(0xFF0F172A).withValues(alpha: 0.14),
                        borderRadius: AppRadius.fullAll,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Event Thread',
                        style: CampusHubGlassStyle.editorial(
                          fontSize: 20,
                          color: CampusHubGlassStyle.inkPrimary(isDark),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: Icon(
                          Icons.close,
                          color: CampusHubGlassStyle.inkMuted(isDark),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.separated(
                      itemCount: event.threadMessages.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 14),
                      itemBuilder: (context, index) => _ThreadMessageItem(
                        message: event.threadMessages[index],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _InlineReplyComposer(
                    controller: modalController,
                    onSend: () => onSendReply(modalController),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  ).whenComplete(modalController.dispose);
}
