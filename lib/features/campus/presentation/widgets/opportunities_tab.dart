import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../domain/models/campus_models.dart';
import 'campus_hub_glass_style.dart';

/// Redesigned Official Hub Opportunities tab matching the liquid-glass
/// editorial Dark and Light HTML specs (closing soon strip, type filter chips,
/// stipend hero cards, spring-pop bookmarks, and interactive detail sheet).
class OpportunitiesTab extends StatelessWidget {
  const OpportunitiesTab({
    super.key,
    required this.opportunities,
    required this.savedOpportunityIds,
    required this.onToggleSave,
    this.activeFilter = CampusOpportunityFilter.all,
    this.onFilterChanged,
  });

  final List<CampusOpportunity> opportunities;
  final Set<String> savedOpportunityIds;
  final ValueChanged<String> onToggleSave;
  final CampusOpportunityFilter activeFilter;
  final ValueChanged<CampusOpportunityFilter>? onFilterChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final closingSoon =
        opportunities.where((o) => o.isClosingSoon).toList(growable: false);
    final filtered = opportunities
        .where((o) => o.matchesFilter(activeFilter))
        .toList(growable: false);

    if (opportunities.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xl),
        child: CampusGlassSurface(
          radius: 28,
          blurSigma: 0,
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            children: <Widget>[
              Icon(
                Icons.work_outline,
                size: 32,
                color: CampusHubGlassStyle.inkMuted(isDark),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'No campus opportunities posted yet',
                textAlign: TextAlign.center,
                style: CampusHubGlassStyle.editorial(
                  fontSize: 20,
                  color: CampusHubGlassStyle.inkPrimary(isDark),
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Verified lab fellowships, internships, and alumni-referred openings will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (closingSoon.isNotEmpty) ...<Widget>[
          _ClosingSoonStrip(
            opportunities: closingSoon,
            savedOpportunityIds: savedOpportunityIds,
            onToggleSave: onToggleSave,
          ),
          const SizedBox(height: 18),
        ],
        if (onFilterChanged != null) ...<Widget>[
          CampusFilterChipBar(
            labels: CampusOpportunityFilter.values
                .map((f) => f.label)
                .toList(growable: false),
            selectedIndex: activeFilter.index,
            onSelected: (index) =>
                onFilterChanged!(CampusOpportunityFilter.values[index]),
          ),
          const SizedBox(height: 16),
        ],
        if (filtered.isEmpty)
          CampusGlassSurface(
            radius: 28,
            blurSigma: 0,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xl,
              vertical: 40,
            ),
            child: Column(
              children: <Widget>[
                Icon(
                  Icons.filter_list_off_outlined,
                  size: 30,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'No ${activeFilter.label.toLowerCase()} opportunities right now',
                  textAlign: TextAlign.center,
                  style: CampusHubGlassStyle.editorial(
                    fontSize: 19,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Try switching back to All to view every verified listing.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: CampusHubGlassStyle.inkMuted(isDark),
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < filtered.length; i++) ...<Widget>[
            _OpportunityCard(
              opportunity: filtered[i],
              isSaved: savedOpportunityIds.contains(filtered[i].id),
              onToggleSave: () => onToggleSave(filtered[i].id),
              onOpenDetail: () => unawaited(
                _showOpportunityDetailSheet(
                  context: context,
                  opportunity: filtered[i],
                  isSaved: savedOpportunityIds.contains(filtered[i].id),
                  onToggleSave: () => onToggleSave(filtered[i].id),
                ),
              ),
            ),
            if (i < filtered.length - 1) const SizedBox(height: 16),
          ],
      ],
    );
  }
}

class _ClosingSoonStrip extends StatelessWidget {
  const _ClosingSoonStrip({
    required this.opportunities,
    required this.savedOpportunityIds,
    required this.onToggleSave,
  });

  final List<CampusOpportunity> opportunities;
  final Set<String> savedOpportunityIds;
  final ValueChanged<String> onToggleSave;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            Text(
              'CLOSING SOON',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.1,
                color: CampusHubGlassStyle.amberText(isDark),
              ),
            ),
            Text(
              'Under 3 days',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: CampusHubGlassStyle.inkMuted(isDark),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var index = 0; index < opportunities.length; index++) ...<Widget>[
                Builder(
                  builder: (context) {
                    final opp = opportunities[index];
                    final countdown = opp.closingCountdown ??
                        (opp.daysRemaining != null
                            ? '${opp.daysRemaining}d'
                            : 'Soon');
                    final progress = opp.closingProgress ??
                        (opp.daysRemaining != null
                            ? ((3.0 - opp.daysRemaining!.clamp(0, 3)) / 3.0)
                                .clamp(0.25, 0.92)
                            : 0.72);

                    return SizedBox(
                      width: 238,
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(22),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => unawaited(
                            _showOpportunityDetailSheet(
                              context: context,
                              opportunity: opp,
                              isSaved: savedOpportunityIds.contains(opp.id),
                              onToggleSave: () => onToggleSave(opp.id),
                            ),
                          ),
                          borderRadius: BorderRadius.circular(22),
                          child: CampusGlassSurface(
                            radius: 22,
                            blurSigma: 0,
                            urgentAmber: true,
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: <Widget>[
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      CampusVerifiedBadge(
                                        label: opp.organization,
                                        isOfficial: true,
                                        isVerified: opp.isVerified,
                                        compact: true,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        opp.roleTitle,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: CampusHubGlassStyle.editorial(
                                          fontSize: 15,
                                          height: 1.25,
                                          color: CampusHubGlassStyle.inkPrimary(
                                            isDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 12),
                                _CountdownRing(
                                  label: countdown,
                                  progress: progress,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (index < opportunities.length - 1)
                  const SizedBox(width: 12),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _CountdownRing extends StatelessWidget {
  const _CountdownRing({
    required this.label,
    required this.progress,
  });

  final String label;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: 48,
      height: 48,
      child: CustomPaint(
        painter: _CountdownRingPainter(
          progress: progress,
          trackColor: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFF0F172A).withValues(alpha: 0.08),
          ringColor: CampusHubGlassStyle.amberRing(isDark),
        ),
        child: Center(
          child: Text(
            label,
            maxLines: 1,
            style: AppTypography.tabular(
              TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: CampusHubGlassStyle.amberText(isDark),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CountdownRingPainter extends CustomPainter {
  const _CountdownRingPainter({
    required this.progress,
    required this.trackColor,
    required this.ringColor,
  });

  final double progress;
  final Color trackColor;
  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide - 4) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke;

    final ringPaint = Paint()
      ..color = ringColor
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.05, 1.0),
      false,
      ringPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _CountdownRingPainter oldDelegate) {
    return progress != oldDelegate.progress ||
        trackColor != oldDelegate.trackColor ||
        ringColor != oldDelegate.ringColor;
  }
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({
    required this.opportunity,
    required this.isSaved,
    required this.onToggleSave,
    required this.onOpenDetail,
  });

  final CampusOpportunity opportunity;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onOpenDetail;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (prefix, amount, unit, extraNote) = opportunity.parsedStipend;
    final tags = opportunity.resolvedEligibilityTags;

    return CampusGlassSurface(
      radius: 28,
      blurSigma: 0,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    _OpportunityTypePill(typeBadge: opportunity.typeBadge),
                    CampusVerifiedBadge(
                      label: opportunity.organization,
                      isOfficial: true,
                      isVerified: opportunity.isVerified,
                    ),
                  ],
                ),
              ),
              CampusBookmarkButton(
                isSaved: isSaved,
                semanticLabel:
                    isSaved ? 'Saved opportunity' : 'Save opportunity',
                onTap: () {
                  final willSave = !isSaved;
                  onToggleSave();
                  if (willSave) {
                    showStitchToast(
                      context,
                      'Saved to your list',
                      icon: Icons.bookmark,
                      iconColor: CampusHubGlassStyle.crimson,
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 12),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onOpenDetail,
              borderRadius: AppRadius.mdAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  opportunity.roleTitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: CampusHubGlassStyle.editorial(
                    fontSize: 22,
                    height: 1.2,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: 6,
            runSpacing: 2,
            children: <Widget>[
              if (prefix != null && prefix.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    prefix,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: CampusHubGlassStyle.inkMuted(isDark),
                    ),
                  ),
                ),
              Text(
                amount,
                style: CampusHubGlassStyle.editorial(
                  fontSize: 34,
                  height: 1.0,
                  tabular: true,
                  color: CampusHubGlassStyle.inkPrimary(isDark),
                ),
              ),
              if (unit != null && unit.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    unit,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: CampusHubGlassStyle.inkMuted(isDark),
                    ),
                  ),
                ),
            ],
          ),
          if (extraNote != null && extraNote.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              extraNote,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: CampusHubGlassStyle.inkMuted(isDark),
              ),
            ),
          ],
          if (tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final tag in tags)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFF0F172A).withValues(alpha: 0.04),
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : const Color(0xFF0F172A).withValues(alpha: 0.08),
                        width: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: CampusHubGlassStyle.subtleInk(isDark),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              _DeadlinePill(opportunity: opportunity),
              Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: AppRadius.fullAll,
                  onTap: () {
                    unawaited(HapticFeedback.selectionClick());
                    onOpenDetail();
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: AppSpacing.minTouchTarget,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            'View details',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: CampusHubGlassStyle.inkPrimary(isDark),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(
                            Icons.arrow_forward,
                            size: 16,
                            color: CampusHubGlassStyle.inkPrimary(isDark),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OpportunityTypePill extends StatelessWidget {
  const _OpportunityTypePill({required this.typeBadge});

  final String typeBadge;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final normalized = typeBadge.trim().toLowerCase();

    final (Color bg, Color border, Color fg) = switch (normalized) {
      'internship' => (
          isDark
              ? const Color(0xFF14B8A6).withValues(alpha: 0.15)
              : const Color(0xFFCCFBF1),
          isDark
              ? const Color(0xFF2DD4BF).withValues(alpha: 0.30)
              : const Color(0xFF14B8A6).withValues(alpha: 0.30),
          CampusHubGlassStyle.tealText(isDark),
        ),
      'research' => (
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
              : const Color(0xFFFEF3C7),
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.32)
              : const Color(0xFFF59E0B).withValues(alpha: 0.35),
          CampusHubGlassStyle.amberText(isDark),
        ),
      'grant' => (
          isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.15)
              : const Color(0xFFEDE9FE),
          isDark
              ? const Color(0xFF8B5CF6).withValues(alpha: 0.35)
              : const Color(0xFF8B5CF6).withValues(alpha: 0.30),
          CampusHubGlassStyle.violetText(isDark),
        ),
      _ => (
          isDark
              ? Colors.white.withValues(alpha: 0.08)
              : const Color(0xFF0F172A).withValues(alpha: 0.05),
          isDark
              ? Colors.white.withValues(alpha: 0.14)
              : const Color(0xFF0F172A).withValues(alpha: 0.10),
          CampusHubGlassStyle.inkPrimary(isDark),
        ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3.5),
        child: Text(
          typeBadge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: fg,
          ),
        ),
      ),
    );
  }
}

class _DeadlinePill extends StatelessWidget {
  const _DeadlinePill({required this.opportunity});

  final CampusOpportunity opportunity;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, Color border, Color fg) = opportunity.isUrgentRed
        ? (
            isDark
                ? CampusHubGlassStyle.crimson.withValues(alpha: 0.18)
                : const Color(0xFFFEE2E2),
            isDark
                ? CampusHubGlassStyle.crimson.withValues(alpha: 0.40)
                : CampusHubGlassStyle.crimson.withValues(alpha: 0.30),
            CampusHubGlassStyle.crimsonText(isDark),
          )
        : opportunity.isUrgentAmber
            ? (
                isDark
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                    : const Color(0xFFFEF3C7),
                isDark
                    ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
                    : const Color(0xFFF59E0B).withValues(alpha: 0.35),
                CampusHubGlassStyle.amberText(isDark),
              )
            : (
                isDark
                    ? Colors.white.withValues(alpha: 0.07)
                    : const Color(0xFF0F172A).withValues(alpha: 0.05),
                isDark
                    ? Colors.white.withValues(alpha: 0.12)
                    : const Color(0xFF0F172A).withValues(alpha: 0.10),
                CampusHubGlassStyle.inkBody(isDark),
              );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        child: Text(
          opportunity.deadline,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTypography.tabular(
            TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> _showOpportunityDetailSheet({
  required BuildContext context,
  required CampusOpportunity opportunity,
  required bool isSaved,
  required VoidCallback onToggleSave,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) {
      final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
      final (prefix, amount, unit, extraNote) = opportunity.parsedStipend;
      var saved = isSaved;

      return StatefulBuilder(
        builder: (context, setSheetState) {
          return SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              padding: const EdgeInsets.all(22),
              decoration: CampusHubGlassStyle.glassCardDecoration(
                isDark: isDark,
                radius: 28,
                elevated: true,
              ).copyWith(
                color: isDark
                    ? const Color(0xFF10131E)
                    : const Color(0xFFFFFFFF),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: <Widget>[
                        _OpportunityTypePill(typeBadge: opportunity.typeBadge),
                        CampusVerifiedBadge(
                          label: opportunity.organization,
                          isOfficial: true,
                          isVerified: opportunity.isVerified,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      opportunity.roleTitle,
                      style: CampusHubGlassStyle.editorial(
                        fontSize: 24,
                        height: 1.18,
                        color: CampusHubGlassStyle.inkPrimary(isDark),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 6,
                      children: <Widget>[
                        if (prefix != null && prefix.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              prefix,
                              style: TextStyle(
                                fontSize: 13,
                                color: CampusHubGlassStyle.inkMuted(isDark),
                              ),
                            ),
                          ),
                        Text(
                          amount,
                          style: CampusHubGlassStyle.editorial(
                            fontSize: 32,
                            height: 1.0,
                            tabular: true,
                            color: CampusHubGlassStyle.inkPrimary(isDark),
                          ),
                        ),
                        if (unit != null && unit.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Text(
                              unit,
                              style: TextStyle(
                                fontSize: 13,
                                color: CampusHubGlassStyle.inkMuted(isDark),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (extraNote != null && extraNote.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        extraNote,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: CampusHubGlassStyle.inkMuted(isDark),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(
                      opportunity.description ??
                          'Verified campus listing published by ${opportunity.organization}. Eligible candidates can save this role and follow department updates.',
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.55,
                        color: CampusHubGlassStyle.inkBody(isDark),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final tag in opportunity.resolvedEligibilityTags)
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : const Color(0xFF0F172A)
                                      .withValues(alpha: 0.04),
                              borderRadius: AppRadius.fullAll,
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : const Color(0xFF0F172A)
                                        .withValues(alpha: 0.08),
                              ),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 5,
                              ),
                              child: Text(
                                tag,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: CampusHubGlassStyle.subtleInk(isDark),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        _DeadlinePill(opportunity: opportunity),
                        const Spacer(),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Material(
                            color: saved
                                ? (isDark
                                    ? const Color(0xFF14B8A6)
                                        .withValues(alpha: 0.18)
                                    : const Color(0xFFCCFBF1))
                                : CampusHubGlassStyle.crimson,
                            borderRadius: AppRadius.fullAll,
                            child: InkWell(
                              borderRadius: AppRadius.fullAll,
                              onTap: () {
                                unawaited(HapticFeedback.selectionClick());
                                final willSave = !saved;
                                setSheetState(() => saved = willSave);
                                onToggleSave();
                                if (willSave) {
                                  showStitchToast(
                                    context,
                                    'Saved to your list',
                                    icon: Icons.bookmark,
                                    iconColor: CampusHubGlassStyle.crimson,
                                  );
                                }
                              },
                              child: SizedBox(
                                height: 48,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: <Widget>[
                                    Icon(
                                      saved
                                          ? Icons.bookmark
                                          : Icons.bookmark_border,
                                      size: 19,
                                      color: saved
                                          ? CampusHubGlassStyle.tealText(isDark)
                                          : Colors.white,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      saved ? 'Saved' : 'Save Opportunity',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: saved
                                            ? CampusHubGlassStyle.tealText(
                                                isDark,
                                              )
                                            : Colors.white,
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
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}
