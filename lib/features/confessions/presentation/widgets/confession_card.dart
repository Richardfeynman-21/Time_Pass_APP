import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_gender_tag.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/confession_models.dart';
import 'confession_glass_style.dart';

/// Liquid Glass campus confession card with Playfair Display quote typography,
/// category-tinted glass variants, color-coded clue chips, and actions that open
/// the View Replies / Guesses screen with its docked anonymous reply bar.
class ConfessionCard extends StatelessWidget {
  const ConfessionCard({
    super.key,
    required this.item,
    required this.onViewGuesses,
    required this.onReply,
    this.onMoreOptions,
    this.customClues,
    this.canDropGuess = true,
  });

  final ConfessionItem item;
  final VoidCallback onViewGuesses;
  final VoidCallback onReply;
  final VoidCallback? onMoreOptions;
  final List<String>? customClues;
  final bool canDropGuess;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNglLight = !isDark && item.category == ConfessionCategory.ngl;
    final inkPrimary =
        isNglLight ? Colors.white : ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = isNglLight
        ? Colors.white.withValues(alpha: 0.85)
        : ConfessionGlassStyle.inkMuted(isDark);
    final dividerColor = isNglLight
        ? Colors.white.withValues(alpha: 0.22)
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF0B0D14).withValues(alpha: 0.07));

    final hasStandardClues = customClues == null &&
        (item.firstLetterClue.isNotEmpty || item.branchClue.isNotEmpty);
    final hasCustomClues = customClues != null && customClues!.isNotEmpty;
    final hasAnyClues = hasStandardClues || hasCustomClues;

    final usesEditorialSerif = item.category != ConfessionCategory.vent &&
        item.category != ConfessionCategory.spotted;
    final bodyText = usesEditorialSerif
        ? formatConfessionQuote(item.body)
        : item.body.trim();

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        category: item.category,
        radius: 28,
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                ConfessionAvatarCircle(
                  itemKey: 'confession:${item.id}',
                  handle: item.authorHandle,
                  initials: confessionInitials(item.authorHandle),
                  avatarEmoji: item.authorAvatarEmoji,
                  size: 40,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            item.displayHeading,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: inkPrimary,
                            ),
                          ),
                          if (TrashlyGenderTag.isDisplayable(item.genderLabel))
                            TrashlyGenderTag(
                              label: item.genderLabel,
                              compact: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 1),
                      Text(
                        TrashlyGenderTag.isDisplayable(item.genderLabel)
                            ? item.timeAgo
                            : '${item.genderLabel} · ${item.timeAgo}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                ConfessionNumberPill(
                  label: '#${item.number}',
                  highlighted: item.isFeatured,
                ),
                if (onMoreOptions != null)
                  TrashlyIconButton(
                    icon: Icons.more_horiz,
                    semanticLabel: 'Confession options',
                    iconSize: 18,
                    visualSize: 32,
                    iconColor: inkMuted,
                    onPressed: onMoreOptions,
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (!item.isAnonymousAuthor &&
                ConfessionTitleChip.shouldDisplay(
                  item.confessionTitle,
                )) ...<Widget>[
              ConfessionTitleChip(
                title: item.confessionTitle,
                category: item.category,
              ),
              const SizedBox(height: 10),
            ],
            Text(
              bodyText,
              style: usesEditorialSerif
                  ? AppTypography.playfairQuote(
                      fontSize: item.isFeatured ? 20 : 19,
                      color: inkPrimary,
                    ).copyWith(
                      height: 1.38,
                      letterSpacing: -0.2,
                      fontWeight: FontWeight.w500,
                    )
                  : TextStyle(
                      fontSize: 15,
                      height: 1.55,
                      fontWeight: FontWeight.w400,
                      color: isNglLight
                          ? Colors.white
                          : ConfessionGlassStyle.inkBody(isDark),
                    ),
            ),
            if (hasAnyClues) ...<Widget>[
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'CLUES',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: inkMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  if (hasCustomClues)
                    Text(
                      '${customClues!.length} ${customClues!.length == 1 ? 'clue' : 'clues'}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: inkMuted,
                      ),
                    )
                  else if (item.isFeatured)
                    Text(
                      '3/3 Unlocked',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? const Color(0xFFFF6B74)
                            : const Color(0xFFB91C1C),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              ConfessionCluesWrap(item: item, customClues: customClues),
            ],
            if (item.isFeatured) ...<Widget>[
              const SizedBox(height: 14),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : const Color(0xFF0B0D14).withValues(alpha: 0.04),
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : const Color(0xFF0B0D14).withValues(alpha: 0.08),
                    width: 1,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.verified_user,
                        size: 16,
                        color: isDark
                            ? const Color(0xFFFF6B74)
                            : const Color(0xFFB91C1C),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Names, phone numbers & roll IDs are auto-blocked by safety guards.',
                          style: textTheme.labelSmall?.copyWith(
                            color: inkMuted,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Divider(height: 1, thickness: 1, color: dividerColor),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                _ReplyAvatarCluster(
                  ringColor: isDark
                      ? const Color(0xFF0E1018)
                      : Colors.white,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: Align(
                      key: ValueKey<int>(item.guessCount),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${item.guessCount} guesses dropped',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? const Color(0xFFDCE2EE)
                                : const Color(0xFF334155),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                Flexible(
                  flex: 3,
                  child: TrashlyButton(
                    label: 'View replies',
                    variant: TrashlyButtonVariant.subtle,
                    size: TrashlyButtonSize.compact,
                    backgroundColor: ConfessionGlassStyle.subtlePillBg(isDark),
                    foregroundColor: inkPrimary,
                    borderColor: ConfessionGlassStyle.subtlePillBorder(isDark),
                    onPressed: onViewGuesses,
                  ),
                ),
                if (canDropGuess) ...<Widget>[
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    flex: 2,
                    child: TrashlyButton(
                      label: 'Reply',
                      variant: TrashlyButtonVariant.primary,
                      size: TrashlyButtonSize.compact,
                      gradient: ConfessionGlassStyle.activeCrimsonGradient(),
                      foregroundColor: Colors.white,
                      borderColor:
                          ConfessionGlassStyle.activePillBorder(isDark),
                      trailingIcon: Icons.arrow_forward,
                      onPressed: onReply,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReplyAvatarCluster extends StatelessWidget {
  const _ReplyAvatarCluster({required this.ringColor});

  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    const colors = <Color>[
      Color(0xFFE5232F),
      Color(0xFF4F5FD9),
      Color(0xFFF59E0B),
    ];
    return SizedBox(
      width: 44,
      height: 20,
      child: Stack(
        children: <Widget>[
          for (var i = 0; i < colors.length; i++)
            Positioned(
              left: i * 12.0,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  color: colors[i],
                  shape: BoxShape.circle,
                  border: Border.all(color: ringColor, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
