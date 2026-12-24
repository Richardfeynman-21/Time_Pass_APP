import 'dart:async' show unawaited;
import 'dart:ui' show ImageFilter;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_cached_image.dart';
import '../../domain/models/campus_models.dart';
import '../providers/campus_provider.dart';
import '../widgets/campus_event_links.dart';
import '../widgets/campus_hub_glass_style.dart';

/// Full-screen liquid-glass Opportunity Detail screen (`/campus/opportunities/:id`)
/// implementing the Dark and Light Trashly Opportunity Detail designs.
class OpportunityDetailScreen extends ConsumerStatefulWidget {
  const OpportunityDetailScreen({
    super.key,
    required this.opportunityId,
    this.initialOpportunity,
  });

  final String opportunityId;
  final CampusOpportunity? initialOpportunity;

  @override
  ConsumerState<OpportunityDetailScreen> createState() =>
      _OpportunityDetailScreenState();
}

class _OpportunityDetailScreenState
    extends ConsumerState<OpportunityDetailScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(campusProvider.notifier).ensureLoaded());
    });
  }

  void _handleBack() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else if (router != null) {
      router.go(AppRoutes.campus);
    }
  }

  Future<void> _handleApply(CampusOpportunity opportunity) async {
    unawaited(HapticFeedback.selectionClick());
    final links = opportunity.portalLinks;
    if (links.isEmpty) {
      showStitchToast(
        context,
        'No application link found for this opportunity.',
        icon: Icons.link_off,
      );
      return;
    }

    if (links.length == 1) {
      showStitchToast(
        context,
        'Opening ${opportunity.organization} portal…',
        icon: Icons.open_in_new,
      );
      final opened = await openExternalEventUrl(links.first.url);
      if (!mounted) return;
      if (!opened) {
        showStitchToast(
          context,
          'Could not open application portal.',
          icon: Icons.error_outline,
        );
      }
      return;
    }

    await showCampusEventLinksSheet(
      context,
      eventTitle: opportunity.roleTitle,
      links: links,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(campusProvider);
    final notifier = ref.read(campusProvider.notifier);

    final opportunity = state.opportunities
        .cast<CampusOpportunity?>()
        .firstWhere(
          (o) => o != null && o.id == widget.opportunityId,
          orElse: () => widget.initialOpportunity,
        );

    final canvasColor = CampusHubGlassStyle.canvasColor(isDark);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;

    if (opportunity == null) {
      return Scaffold(
        backgroundColor: canvasColor,
        body: Stack(
          children: <Widget>[
            const Positioned.fill(child: CampusHubAmbientBackdrop()),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _HeaderCircleButton(
                      icon: Icons.arrow_back,
                      semanticLabel: 'Back to Opportunities',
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
                                Icons.work_off_outlined,
                                size: 36,
                                color: CampusHubGlassStyle.inkMuted(isDark),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Opportunity not found',
                                style: CampusHubGlassStyle.editorial(
                                  fontSize: 22,
                                  color: CampusHubGlassStyle.inkPrimary(isDark),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'This listing may have closed or is still loading.',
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

    final isSaved = state.isOpportunitySaved(opportunity.id);
    final hasLinks = opportunity.portalLinks.isNotEmpty;
    final headerHeight = topPad + 64.0;

    return Scaffold(
      backgroundColor: canvasColor,
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: CampusHubAmbientBackdrop()),

          // Main scrollable content
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              headerHeight + 20,
              16,
              112 + bottomPad,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (opportunity.imageUrl != null &&
                        opportunity.imageUrl!.trim().isNotEmpty) ...<Widget>[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: AspectRatio(
                          aspectRatio: 16 / 9,
                          child: TrashlyCachedImage(
                            url: opportunity.imageUrl!.trim(),
                            fit: BoxFit.cover,
                            cacheWidth: 1080,
                            errorBuilder: (_, _, _) => const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _HeroSummaryCard(opportunity: opportunity),
                    const SizedBox(height: 20),
                    _AboutOpportunityCard(opportunity: opportunity),
                    if (opportunity.selectionProcess.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 20),
                      _SelectionProcessCard(
                        steps: opportunity.selectionProcess,
                      ),
                    ],
                    if (opportunity.importantDates.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 20),
                      _ImportantDatesCard(
                        dates: opportunity.importantDates,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Sticky frosted header
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  padding: EdgeInsets.fromLTRB(16, topPad + 12, 16, 12),
                  decoration: BoxDecoration(
                    color: canvasColor.withValues(alpha: 0.82),
                    border: Border(
                      bottom: BorderSide(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.07)
                            : const Color(0xFF0F172A).withValues(alpha: 0.06),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 680),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          _HeaderCircleButton(
                            icon: Icons.arrow_back,
                            semanticLabel: 'Back to Opportunities',
                            onTap: _handleBack,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: _VerifiedDepartmentBadge(
                              organization: opportunity.organization,
                              isVerified: opportunity.isVerified,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _HeaderCircleButton(
                            icon: Icons.ios_share,
                            semanticLabel: 'Share opportunity',
                            onTap: () {
                              unawaited(HapticFeedback.selectionClick());
                              showStitchToast(
                                context,
                                'Opportunity link copied to share',
                                icon: Icons.ios_share,
                                iconColor: CampusHubGlassStyle.tealIcon(isDark),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Sticky floating bottom action bar
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + bottomPad,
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
                        label: isSaved ? 'Saved opportunity' : 'Save opportunity',
                        child: Material(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : const Color(0xFF0F172A).withValues(alpha: 0.05),
                          shape: CircleBorder(
                            side: BorderSide(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.15)
                                  : const Color(0xFF0F172A)
                                      .withValues(alpha: 0.10),
                            ),
                          ),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              unawaited(HapticFeedback.selectionClick());
                              final willSave = !isSaved;
                              unawaited(
                                notifier.toggleSavedOpportunity(opportunity.id),
                              );
                              showStitchToast(
                                context,
                                willSave
                                    ? 'Saved to your list'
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
                                    : CampusHubGlassStyle.inkMuted(isDark),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Material(
                          color: hasLinks
                              ? CampusHubGlassStyle.crimson
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : const Color(0xFF0F172A)
                                      .withValues(alpha: 0.08)),
                          borderRadius: AppRadius.fullAll,
                          child: InkWell(
                            borderRadius: AppRadius.fullAll,
                            onTap: () => unawaited(_handleApply(opportunity)),
                            child: Container(
                              height: 48,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                borderRadius: AppRadius.fullAll,
                                boxShadow: hasLinks
                                    ? CampusHubGlassStyle.activeCrimsonShadow(
                                        isDark,
                                      )
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      hasLinks
                                          ? 'Apply on portal'
                                          : 'No portal link',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: hasLinks
                                            ? Colors.white
                                            : CampusHubGlassStyle.inkMuted(
                                                isDark,
                                              ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    hasLinks
                                        ? Icons.arrow_outward
                                        : Icons.link_off,
                                    size: 17,
                                    color: hasLinks
                                        ? Colors.white
                                        : CampusHubGlassStyle.inkMuted(isDark),
                                  ),
                                ],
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
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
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
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.white.withValues(alpha: 0.85),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.94),
                    width: 1,
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.36)
                          : const Color(0xFF0F172A).withValues(alpha: 0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: CampusHubGlassStyle.inkPrimary(isDark),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _VerifiedDepartmentBadge extends StatelessWidget {
  const _VerifiedDepartmentBadge({
    required this.organization,
    required this.isVerified,
  });

  final String organization;
  final bool isVerified;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final label =
        isVerified ? 'Verified · $organization' : organization;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF14B8A6).withValues(alpha: 0.13)
            : const Color(0xFF0D9488).withValues(alpha: 0.10),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark
              ? const Color(0xFF2DD4BF).withValues(alpha: 0.30)
              : const Color(0xFF0D9488).withValues(alpha: 0.28),
          width: 1,
        ),
        boxShadow: isDark
            ? <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF14B8A6).withValues(alpha: 0.18),
                  blurRadius: 14,
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            Icons.verified,
            size: 13,
            color: CampusHubGlassStyle.tealText(isDark),
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: CampusHubGlassStyle.tealText(isDark),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroSummaryCard extends StatelessWidget {
  const _HeroSummaryCard({required this.opportunity});

  final CampusOpportunity opportunity;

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
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: <Widget>[
              _TypeBadge(typeBadge: opportunity.typeBadge),
              _UrgencyDeadlineBadge(opportunity: opportunity),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            opportunity.roleTitle,
            style: CampusHubGlassStyle.editorial(
              fontSize: 26,
              height: 1.18,
              letterSpacing: -0.24,
              color: CampusHubGlassStyle.inkPrimary(isDark),
            ),
          ),
          if (_hasDisplayablePerkDetail(amount) ||
              (extraNote != null && extraNote.isNotEmpty) ||
              tags.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                if (_hasDisplayablePerkDetail(amount))
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: _isMonetaryDetail(amount)
                          ? (isDark
                              ? const Color(0xFF0D9488).withValues(alpha: 0.18)
                              : const Color(0xFFCCFBF1).withValues(alpha: 0.85))
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFF0F172A).withValues(alpha: 0.045)),
                      borderRadius: AppRadius.fullAll,
                      border: Border.all(
                        color: _isMonetaryDetail(amount)
                            ? (isDark
                                ? const Color(0xFF2DD4BF).withValues(alpha: 0.38)
                                : const Color(0xFF0D9488).withValues(alpha: 0.30))
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : const Color(0xFF0F172A).withValues(alpha: 0.09)),
                        width: 1,
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            _isMonetaryDetail(amount)
                                ? Icons.payments_outlined
                                : Icons.auto_awesome_outlined,
                            size: 13,
                            color: _isMonetaryDetail(amount)
                                ? CampusHubGlassStyle.tealText(isDark)
                                : CampusHubGlassStyle.inkBody(isDark),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              <String>[
                                if (prefix != null && prefix.isNotEmpty) prefix,
                                amount,
                                if (unit != null && unit.isNotEmpty) unit,
                              ].join(' '),
                              style: AppTypography.tabular(
                                TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _isMonetaryDetail(amount)
                                      ? CampusHubGlassStyle.tealText(isDark)
                                      : CampusHubGlassStyle.inkBody(isDark),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                if (extraNote != null && extraNote.isNotEmpty)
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
                        horizontal: 11,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.schedule_outlined,
                            size: 13,
                            color: CampusHubGlassStyle.inkMuted(isDark),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              extraNote,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: CampusHubGlassStyle.inkBody(isDark),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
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
                        horizontal: 11,
                        vertical: 5,
                      ),
                      child: Text(
                        tag,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFFE2E8F0)
                              : const Color(0xFF334155),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

bool _hasDisplayablePerkDetail(String raw) {
  final normalized = raw.trim().toLowerCase();
  if (normalized.isEmpty) return false;
  const hiddenValues = <String>{
    'n/a',
    'na',
    'none',
    'nil',
    'null',
    '-',
    '—',
    'unpaid',
    'no stipend',
    'not applicable',
    'not specified',
    '0',
    '₹0',
    '\$0',
  };
  return !hiddenValues.contains(normalized);
}

bool _isMonetaryDetail(String raw) => RegExp(r'[₹$€£]\s*\d').hasMatch(raw);

class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.typeBadge});

  final String typeBadge;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lower = typeBadge.trim().toLowerCase();
    final (Color bg, Color border, Color fg) = switch (lower) {
      'research' => (
          isDark
              ? const Color(0xFF6366F1).withValues(alpha: 0.16)
              : const Color(0xFFEEF2FF),
          isDark
              ? const Color(0xFF818CF8).withValues(alpha: 0.32)
              : const Color(0xFF6366F1).withValues(alpha: 0.30),
          CampusHubGlassStyle.violetText(isDark),
        ),
      'grant' => (
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
              : const Color(0xFFFEF3C7),
          isDark
              ? const Color(0xFFF59E0B).withValues(alpha: 0.35)
              : const Color(0xFFF59E0B).withValues(alpha: 0.35),
          CampusHubGlassStyle.amberText(isDark),
        ),
      _ => (
          isDark
              ? const Color(0xFF14B8A6).withValues(alpha: 0.15)
              : const Color(0xFFCCFBF1),
          isDark
              ? const Color(0xFF2DD4BF).withValues(alpha: 0.30)
              : const Color(0xFF14B8A6).withValues(alpha: 0.30),
          CampusHubGlassStyle.tealText(isDark),
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        typeBadge.isEmpty ? 'Opportunity' : typeBadge,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _UrgencyDeadlineBadge extends StatelessWidget {
  const _UrgencyDeadlineBadge({required this.opportunity});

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
                : CampusHubGlassStyle.crimson.withValues(alpha: 0.32),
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
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFF0F172A).withValues(alpha: 0.05),
                isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : const Color(0xFF0F172A).withValues(alpha: 0.10),
                CampusHubGlassStyle.inkMuted(isDark),
              );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        opportunity.deadline,
        style: AppTypography.tabular(
          TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: fg,
          ),
        ),
      ),
    );
  }
}

class _AboutOpportunityCard extends StatelessWidget {
  const _AboutOpportunityCard({required this.opportunity});

  final CampusOpportunity opportunity;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return CampusGlassSurface(
      radius: 28,
      blurSigma: 0,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'About this opportunity',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: CampusHubGlassStyle.inkPrimary(isDark),
            ),
          ),
          const SizedBox(height: 12),
          CampusLinkedText(
            text: opportunity.description ??
                'Verified campus listing published by ${opportunity.organization}. Eligible candidates can save this role and follow department updates.',
            style: TextStyle(
              fontSize: 14,
              height: 1.6,
              color: CampusHubGlassStyle.inkBody(isDark),
            ),
          ),
        ],
      ),
    );
  }
}

class _SelectionProcessCard extends StatelessWidget {
  const _SelectionProcessCard({required this.steps});

  final List<String> steps;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dotColors = <Color>[
      CampusHubGlassStyle.crimson,
      CampusHubGlassStyle.tealIcon(isDark),
      isDark ? CampusHubGlassStyle.indigo : const Color(0xFF4F46E5),
    ];

    return CampusGlassSurface(
      radius: 28,
      blurSigma: 0,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Selection process',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: CampusHubGlassStyle.inkPrimary(isDark),
            ),
          ),
          const SizedBox(height: 12),
          for (var i = 0; i < steps.length; i++) ...<Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 7),
                  decoration: BoxDecoration(
                    color: dotColors[i % dotColors.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    steps[i],
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: CampusHubGlassStyle.inkBody(isDark),
                    ),
                  ),
                ),
              ],
            ),
            if (i < steps.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _ImportantDatesCard extends StatelessWidget {
  const _ImportantDatesCard({required this.dates});

  final List<CampusOpportunityDate> dates;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accentColors = <Color>[
      CampusHubGlassStyle.amberText(isDark),
      CampusHubGlassStyle.tealText(isDark),
      isDark ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5),
    ];

    return CampusGlassSurface(
      radius: 28,
      blurSigma: 0,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Important dates',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: CampusHubGlassStyle.inkPrimary(isDark),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (var i = 0; i < dates.length; i++) ...<Widget>[
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.04)
                          : const Color(0xFF0F172A).withValues(alpha: 0.03),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFF0F172A).withValues(alpha: 0.06),
                        width: 1,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          dates[i].label.toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                            color: accentColors[i % accentColors.length],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dates[i].dateLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTypography.tabular(
                            TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: CampusHubGlassStyle.inkPrimary(isDark),
                            ),
                          ),
                        ),
                        if (dates[i].timeLabel != null &&
                            dates[i].timeLabel!.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            dates[i].timeLabel!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.tabular(
                              TextStyle(
                                fontSize: 11,
                                color: CampusHubGlassStyle.inkMuted(isDark),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (i < dates.length - 1) const SizedBox(width: 8),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
