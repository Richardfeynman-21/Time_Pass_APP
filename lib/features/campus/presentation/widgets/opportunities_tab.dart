import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_card.dart';
import '../../domain/models/campus_models.dart';

/// Stitch Opportunities tab displaying verified Research, Internship, and Grant
/// cards with full-width interactive Save / Saved bars and toast feedback.
class OpportunitiesTab extends StatelessWidget {
  const OpportunitiesTab({
    super.key,
    required this.opportunities,
    required this.savedOpportunityIds,
    required this.onToggleSave,
  });

  final List<CampusOpportunity> opportunities;
  final Set<String> savedOpportunityIds;
  final ValueChanged<String> onToggleSave;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    if (opportunities.isEmpty) {
      return TrashlyCard(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: <Widget>[
            Icon(
              Icons.work_outline,
              size: 32,
              color: colors.inkMuted,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'No campus opportunities posted yet',
              textAlign: TextAlign.center,
              style: textTheme.titleSmall?.copyWith(color: colors.inkPrimary),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'Verified lab fellowships, internships, and alumni-referred openings will appear here.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        for (var i = 0; i < opportunities.length; i++) ...<Widget>[
          _OpportunityCard(
            opportunity: opportunities[i],
            isSaved: savedOpportunityIds.contains(opportunities[i].id),
            onToggleSave: () => onToggleSave(opportunities[i].id),
          ),
          if (i < opportunities.length - 1)
            const SizedBox(height: AppSpacing.md),
        ],
      ],
    );
  }
}

class _OpportunityCard extends StatelessWidget {
  const _OpportunityCard({
    required this.opportunity,
    required this.isSaved,
    required this.onToggleSave,
  });

  final CampusOpportunity opportunity;
  final bool isSaved;
  final VoidCallback onToggleSave;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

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
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              _OpportunityCategoryPill(typeBadge: opportunity.typeBadge),
              _VerifiedDepartmentPill(
                organization: opportunity.organization,
                isVerified: opportunity.isVerified,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            opportunity.roleTitle,
            style: textTheme.titleMedium?.copyWith(
              color: colors.inkPrimary,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.17,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.payments_outlined,
                  size: 16,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  opportunity.stipendOrPerk,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  Icons.school_outlined,
                  size: 16,
                  color: colors.inkMuted,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  opportunity.eligibility,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.inkMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          _OpportunitySaveBar(
            isSaved: isSaved,
            deadline: opportunity.deadline,
            onTap: () {
              final willSave = !isSaved;
              onToggleSave();
              if (willSave) {
                showStitchToast(
                  context,
                  'Saved to your list',
                  icon: Icons.bookmark,
                  iconColor:
                      isDark ? AppColors.darkRedText : AppColors.lightSurface,
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _OpportunityCategoryPill extends StatelessWidget {
  const _OpportunityCategoryPill({required this.typeBadge});

  final String typeBadge;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final normalized = typeBadge.trim().toLowerCase();

    final (Color bg, Color fg, Color? borderColor) = switch (normalized) {
      'research' => (
          isDark ? AppColors.darkAmberSoft : AppColors.lightAmberSoft,
          isDark ? AppColors.darkAmber : AppColors.lightAmber,
          null,
        ),
      'internship' => (
          isDark ? AppColors.darkEmeraldSoft : AppColors.lightEmeraldSoft,
          isDark ? AppColors.darkEmerald : AppColors.lightEmerald,
          null,
        ),
      _ => (
          isDark ? colors.surfaceRecessed : AppColors.lightSurfaceSubtle,
          colors.inkPrimary,
          colors.border,
        ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: borderColor == null
            ? null
            : Border.all(color: borderColor, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: AppSpacing.xxs,
        ),
        child: Text(
          typeBadge,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: (textTheme.labelSmall ??
                  const TextStyle(fontSize: 11, fontWeight: FontWeight.w600))
              .copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _VerifiedDepartmentPill extends StatelessWidget {
  const _VerifiedDepartmentPill({
    required this.organization,
    required this.isVerified,
  });

  final String organization;
  final bool isVerified;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final bg = isVerified
        ? (isDark ? AppColors.darkBlueSoft : AppColors.lightBlueSoft)
        : colors.surfaceRecessed;
    final fg = isVerified ? colors.accentBlue : colors.inkMuted;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: isVerified
            ? null
            : Border.all(color: colors.border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 10,
          vertical: AppSpacing.xxs,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (isVerified) ...<Widget>[
              Icon(Icons.verified, size: 13, color: fg),
              const SizedBox(width: AppSpacing.xxs),
            ],
            Flexible(
              child: Text(
                organization,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (textTheme.labelSmall ??
                        const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ))
                    .copyWith(
                  color: fg,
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

class _OpportunitySaveBar extends StatefulWidget {
  const _OpportunitySaveBar({
    required this.isSaved,
    required this.deadline,
    required this.onTap,
  });

  final bool isSaved;
  final String deadline;
  final VoidCallback onTap;

  @override
  State<_OpportunitySaveBar> createState() => _OpportunitySaveBarState();
}

class _OpportunitySaveBarState extends State<_OpportunitySaveBar> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final Color bg;
    final Color borderColor;
    final double borderWidth;
    final Color actionFg;
    final Color deadlineFg;

    if (widget.isSaved) {
      bg = isDark ? AppColors.darkRedTint : AppColors.lightSurfaceSubtle;
      borderColor =
          isDark ? AppColors.darkPrimaryAccent : AppColors.lightInkPrimary;
      borderWidth = isDark ? 1.0 : 1.5;
      actionFg = isDark ? AppColors.darkRedText : AppColors.lightInkPrimary;
      deadlineFg = colors.inkMuted;
    } else if (_isPressed) {
      bg = isDark ? colors.surfacePressed : AppColors.lightBorder;
      borderColor =
          isDark ? colors.border : colors.inkMuted.withValues(alpha: 0.4);
      borderWidth = 1.0;
      actionFg = colors.inkPrimary;
      deadlineFg =
          isDark ? colors.inkMuted : colors.inkPrimary.withValues(alpha: 0.8);
    } else {
      bg = isDark ? colors.surfaceRecessed : AppColors.lightSurfaceSubtle;
      borderColor = colors.border;
      borderWidth = 1.0;
      actionFg = colors.inkPrimary;
      deadlineFg = colors.inkMuted;
    }

    void handleTap() {
      unawaited(HapticFeedback.selectionClick());
      widget.onTap();
    }

    return Semantics(
      button: true,
      toggled: widget.isSaved,
      label: widget.isSaved
          ? 'Saved, ${widget.deadline}'
          : 'Save opportunity, ${widget.deadline}',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.mdAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: handleTap,
          onHighlightChanged: (pressed) {
            if (_isPressed != pressed) {
              setState(() {
                _isPressed = pressed;
              });
            }
          },
          borderRadius: AppRadius.mdAll,
          splashColor: isDark
              ? Colors.white.withValues(alpha: 0.10)
              : AppColors.lightInkPrimary.withValues(alpha: 0.12),
          highlightColor: Colors.transparent,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(minHeight: 56),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: AppRadius.mdAll,
              border: Border.all(color: borderColor, width: borderWidth),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: Icon(
                          widget.isSaved
                              ? Icons.bookmark
                              : Icons.bookmark_border,
                          key: ValueKey<bool>(widget.isSaved),
                          size: 20,
                          color: actionFg,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Flexible(
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 160),
                          child: Text(
                            widget.isSaved ? 'Saved' : 'Save',
                            key: ValueKey<bool>(widget.isSaved),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: (textTheme.labelMedium ??
                                    const TextStyle(fontSize: 13))
                                .copyWith(
                              color: actionFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Flexible(
                  child: Text(
                    widget.deadline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: textTheme.bodySmall?.copyWith(
                      color: deadlineFg,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
