import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../domain/models/confession_models.dart';

/// Shared Liquid Glass surface tokens, ambient glows, category filters, badges,
/// and clue chips matching the Campus Confessions & View Replies HTML designs.
abstract final class ConfessionGlassStyle {
  static Color canvasColor(bool isDark) =>
      isDark ? const Color(0xFF07080D) : const Color(0xFFF4F5FA);

  static Color inkPrimary(bool isDark) =>
      isDark ? const Color(0xFFF8FAFC) : const Color(0xFF0B0D14);

  static Color inkBody(bool isDark) =>
      isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);

  static Color inkMuted(bool isDark) =>
      isDark ? const Color(0xFF9BA4B8) : const Color(0xFF525E75);

  static LinearGradient activeCrimsonGradient() => const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[Color(0xFFD91E2A), Color(0xFFB91C1C)],
      );

  static Color activePillBorder(bool isDark) =>
      Colors.white.withValues(alpha: isDark ? 0.34 : 0.45);

  static Color subtlePillBg(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.10)
      : const Color(0xFF0B0D14).withValues(alpha: 0.07);

  static Color subtlePillBorder(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.18)
      : const Color(0xFF0B0D14).withValues(alpha: 0.08);

  static BoxDecoration cardDecoration({
    required bool isDark,
    ConfessionCategory category = ConfessionCategory.guessWho,
    double radius = 28.0,
  }) {
    final borderRadius = BorderRadius.circular(radius);

    if (category == ConfessionCategory.ngl) {
      return BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[
                  const Color(0xFFE5232F).withValues(alpha: 0.26),
                  const Color(0xFF412D87).withValues(alpha: 0.34),
                  const Color(0xFF242C6E).withValues(alpha: 0.42),
                ]
              : const <Color>[
                  Color(0xFFE5232F),
                  Color(0xFF5B3FA6),
                  Color(0xFF37429C),
                ],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.18 : 0.45),
          width: 1,
        ),
      );
    }

    if (category == ConfessionCategory.crush) {
      return BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[
                  const Color(0xFFF43F5E).withValues(alpha: 0.18),
                  const Color(0xFFE5232F).withValues(alpha: 0.08),
                  Colors.white.withValues(alpha: 0.03),
                ]
              : <Color>[
                  const Color(0xFFFFE4E6).withValues(alpha: 0.90),
                  const Color(0xFFFFF1F2).withValues(alpha: 0.88),
                ],
        ),
        border: Border.all(
          color: isDark
              ? const Color(0xFFFB7185).withValues(alpha: 0.24)
              : const Color(0xFFFDA4AF).withValues(alpha: 0.65),
          width: 1,
        ),
      );
    }

    if (category == ConfessionCategory.shoutout) {
      return BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[
                  const Color(0xFFF59E0B).withValues(alpha: 0.16),
                  const Color(0xFFD97706).withValues(alpha: 0.07),
                  Colors.white.withValues(alpha: 0.03),
                ]
              : <Color>[
                  const Color(0xFFFEF3C7).withValues(alpha: 0.88),
                  const Color(0xFFFFFBEB).withValues(alpha: 0.90),
                ],
        ),
        border: Border.all(
          color: isDark
              ? const Color(0xFFFBBF24).withValues(alpha: 0.22)
              : const Color(0xFFFCD34D).withValues(alpha: 0.65),
          width: 1,
        ),
      );
    }

    if (category == ConfessionCategory.vent) {
      return BoxDecoration(
        borderRadius: borderRadius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? <Color>[
                  const Color(0xFF4F5FD9).withValues(alpha: 0.20),
                  const Color(0xFF2E387E).withValues(alpha: 0.12),
                  Colors.white.withValues(alpha: 0.03),
                ]
              : <Color>[
                  const Color(0xFFE0E7FF).withValues(alpha: 0.88),
                  const Color(0xFFEEF2FF).withValues(alpha: 0.90),
                ],
        ),
        border: Border.all(
          color: isDark
              ? const Color(0xFF818CF8).withValues(alpha: 0.22)
              : const Color(0xFFA5B4FC).withValues(alpha: 0.65),
          width: 1,
        ),
      );
    }

    return BoxDecoration(
      borderRadius: borderRadius,
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: isDark
            ? <Color>[
                Colors.white.withValues(alpha: 0.085),
                Colors.white.withValues(alpha: 0.032),
              ]
            : <Color>[
                Colors.white.withValues(alpha: 0.92),
                Colors.white.withValues(alpha: 0.76),
              ],
      ),
      border: Border.all(
        color: isDark
            ? Colors.white.withValues(alpha: 0.14)
            : Colors.white.withValues(alpha: 0.96),
        width: 1,
      ),
    );
  }
}

/// Non-interactive ambient crimson, indigo, and amber glows matching the HTML canvas.
class ConfessionsAmbientBackdrop extends StatelessWidget {
  const ConfessionsAmbientBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: -80,
            left: -40,
            right: -40,
            child: Center(
              child: Container(
                width: 340,
                height: 340,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFFE5232F)
                          .withValues(alpha: isDark ? 0.18 : 0.11),
                      const Color(0xFFE5232F).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 220,
            right: -110,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFF4F5FD9)
                        .withValues(alpha: isDark ? 0.22 : 0.11),
                    const Color(0xFF4F5FD9).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 120,
            left: -100,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFF59E0B)
                        .withValues(alpha: isDark ? 0.10 : 0.09),
                    const Color(0xFFF59E0B).withValues(alpha: 0.0),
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

/// Horizontally scrolling liquid-glass category chips row (`All`, `Guess Who`,
/// `NGL`, `Crush`, `Shoutout`, `Vent`, `Spotted`) with >= 48dp hit targets.
class ConfessionCategoryFilterBar extends StatelessWidget {
  const ConfessionCategoryFilterBar({
    super.key,
    required this.activeCategory,
    required this.onSelected,
    this.horizontalPadding = AppSpacing.screenMargin,
  });

  final ConfessionCategory activeCategory;
  final ValueChanged<ConfessionCategory> onSelected;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    return SizedBox(
      height: AppSpacing.minTouchTarget,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: horizontalPadding),
        itemCount: ConfessionCategory.values.length,
        separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
        itemBuilder: (context, index) {
          final category = ConfessionCategory.values[index];
          final selected = category == activeCategory;
          final textColor = selected
              ? Colors.white
              : (isDark ? const Color(0xFFC9D1E0) : const Color(0xFF334155));

          return Semantics(
            button: true,
            selected: selected,
            label: '${category.label} filter',
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: AppRadius.fullAll,
                onTap: () {
                  unawaited(HapticFeedback.selectionClick());
                  onSelected(category);
                },
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: AppSpacing.minTouchTarget,
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: Center(
                    widthFactor: 1.0,
                    child: AnimatedContainer(
                      duration: reduceMotion
                          ? Duration.zero
                          : const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        gradient: selected
                            ? ConfessionGlassStyle.activeCrimsonGradient()
                            : null,
                        color: selected
                            ? null
                            : (isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : Colors.white.withValues(alpha: 0.85)),
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(
                          color: selected
                              ? ConfessionGlassStyle.activePillBorder(isDark)
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.11)
                                  : const Color(0xFF0B0D14)
                                      .withValues(alpha: 0.08)),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(category.icon, size: 15, color: textColor),
                          const SizedBox(width: 6),
                          Text(
                            category.label,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: textColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Shared circular avatar for confessions & guesses with anonymous image support.
class ConfessionAvatarCircle extends StatelessWidget {
  const ConfessionAvatarCircle({
    super.key,
    required this.itemKey,
    required this.handle,
    required this.initials,
    this.avatarEmoji,
    this.size = 40.0,
  });

  final String itemKey;
  final String handle;
  final String initials;
  final String? avatarEmoji;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final anonAsset = TrashlyAnonAvatars.assetForPost(
      itemId: itemKey,
      authorHandle: handle,
    );
    if (anonAsset != null) {
      return TrashlyAvatar(
        assetPath: anonAsset,
        initials: initials,
        size: size,
        backgroundColor:
            isDark ? Colors.white.withValues(alpha: 0.08) : Colors.white,
        borderColor: Colors.white.withValues(alpha: isDark ? 0.25 : 0.9),
      );
    }

    final emoji = avatarEmoji?.trim();
    if (emoji != null && emoji.isNotEmpty) {
      return TrashlyAvatar(
        emoji: emoji,
        initials: initials,
        size: size,
      );
    }

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFFE5232F), Color(0xFF4F5FD9)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.25 : 0.9),
          width: 1,
        ),
      ),
      child: Text(
        initials,
        style: TextStyle(
          fontSize: size * 0.32,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Subtle confession title badge shown when a confession specifies a title
/// such as `NGL`, `Guess Who`, or a custom heading.
class ConfessionTitleChip extends StatelessWidget {
  const ConfessionTitleChip({
    super.key,
    required this.title,
    required this.category,
  });

  final String title;
  final ConfessionCategory category;

  static bool shouldDisplay(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return false;
    final lower = trimmed.toLowerCase();
    return lower != 'confession' && lower != 'guess who';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isNgl = category == ConfessionCategory.ngl ||
        title.trim().toLowerCase() == 'ngl';
    final isNglLight = !isDark && isNgl;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: isNglLight
            ? Colors.white.withValues(alpha: 0.20)
            : (isNgl
                ? Colors.white.withValues(alpha: 0.12)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFF0B0D14).withValues(alpha: 0.05))),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isNglLight
              ? Colors.white.withValues(alpha: 0.30)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.16)
                  : const Color(0xFF0B0D14).withValues(alpha: 0.08)),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isNgl ? Icons.bolt : Icons.auto_awesome,
              size: 13,
              color: isNglLight
                  ? Colors.white
                  : (isDark
                      ? const Color(0xFFFF6B74)
                      : const Color(0xFFB91C1C)),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                title.trim(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isNglLight
                      ? Colors.white
                      : ConfessionGlassStyle.inkPrimary(isDark),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Crimson confession number pill matching `#204` / `Confession #306`.
class ConfessionNumberPill extends StatelessWidget {
  const ConfessionNumberPill({
    super.key,
    required this.label,
    required this.highlighted,
  });

  final String label;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = highlighted
        ? (isDark
            ? const Color(0xFFE5232F).withValues(alpha: 0.18)
            : const Color(0xFFFFE4E6))
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFF0B0D14).withValues(alpha: 0.06));
    final border = highlighted
        ? (isDark
            ? const Color(0xFFFF5A65).withValues(alpha: 0.35)
            : const Color(0xFFFDA4AF))
        : (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.transparent);
    final textColor = highlighted
        ? (isDark ? const Color(0xFFFFD5D8) : const Color(0xFFB91C1C))
        : (isDark ? const Color(0xFFDCE2EE) : const Color(0xFF334155));

    return DecoratedBox(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: AppTypography.tabular(
            TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
        ),
      ),
    );
  }
}

/// Emerald `Public` badge matching the HTML Guess Who cards.
class ConfessionPublicPill extends StatelessWidget {
  const ConfessionPublicPill({super.key, this.label = 'Public'});

  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF10B981).withValues(alpha: 0.18)
            : const Color(0xFFD1FAE5),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark
              ? const Color(0xFF34D399).withValues(alpha: 0.35)
              : const Color(0xFF6EE7B7),
          width: 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color:
                isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46),
          ),
        ),
      ),
    );
  }
}

/// Shared clues chip wrap used by both `ConfessionCard` and `GuessesScreen`.
class ConfessionCluesWrap extends StatelessWidget {
  const ConfessionCluesWrap({
    super.key,
    required this.item,
    this.customClues,
  });

  final ConfessionItem item;
  final List<String>? customClues;

  static (IconData icon, Color lightColor, Color darkColor) _clueIconForText(
    String text,
  ) {
    final lower = text.toLowerCase();
    if (lower.contains('hostel') ||
        lower.contains('1.8k') ||
        lower.contains('1k') ||
        lower.contains('library') ||
        lower.contains('wing') ||
        lower.contains('floor')) {
      return (
        Icons.apartment,
        const Color(0xFFB91C1C),
        const Color(0xFFFF6B74),
      );
    }
    if (lower.contains('initial') ||
        lower.contains('starts with') ||
        lower.contains('letter')) {
      return (
        Icons.sort_by_alpha,
        const Color(0xFFB45309),
        const Color(0xFFFBBF24),
      );
    }
    if (lower.contains('branch') ||
        lower.contains('cse') ||
        lower.contains('ece') ||
        lower.contains('eee') ||
        lower.contains('mech')) {
      return (
        Icons.memory,
        const Color(0xFF3730A3),
        const Color(0xFFA5B4FC),
      );
    }
    return (
      Icons.auto_awesome,
      const Color(0xFF3730A3),
      const Color(0xFFA5B4FC),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final clues = <({IconData icon, Color color, String label, String value})>[];

    if (customClues != null) {
      for (final raw in customClues!) {
        final trimmed = raw.trim();
        if (trimmed.isEmpty) continue;
        final spec = _clueIconForText(trimmed);
        clues.add((
          icon: spec.$1,
          color: isDark ? spec.$3 : spec.$2,
          label: '',
          value: trimmed,
        ));
      }
    } else {
      if (item.firstLetterClue.isNotEmpty) {
        clues.add((
          icon: Icons.sort_by_alpha,
          color: isDark ? const Color(0xFFFBBF24) : const Color(0xFFB45309),
          label: item.isFeatured ? 'Initial:' : 'First Letter:',
          value: item.firstLetterClue,
        ));
      }
      if (item.branchClue.isNotEmpty) {
        clues.add((
          icon: Icons.memory,
          color: isDark ? const Color(0xFFA5B4FC) : const Color(0xFF3730A3),
          label: 'Branch:',
          value: item.branchClue,
        ));
      }
    }

    if (clues.isEmpty) return const SizedBox.shrink();

    final pillBg = isDark
        ? Colors.white.withValues(alpha: 0.07)
        : const Color(0xFF0B0D14).withValues(alpha: 0.05);
    final pillBorder = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : const Color(0xFF0B0D14).withValues(alpha: 0.08);
    final textColor =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF1E293B);

    return Wrap(
      spacing: AppSpacing.xs,
      runSpacing: AppSpacing.xs,
      children: <Widget>[
        for (final clue in clues)
          DecoratedBox(
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: AppRadius.fullAll,
              border: Border.all(color: pillBorder, width: 1),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(clue.icon, size: 14, color: clue.color),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      clue.label.isEmpty
                          ? clue.value
                          : '${clue.label} ${clue.value}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Quotes a confession body cleanly unless already quoted.
String formatConfessionQuote(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return trimmed;
  if ((trimmed.startsWith('“') && trimmed.endsWith('”')) ||
      (trimmed.startsWith('"') && trimmed.endsWith('"'))) {
    return trimmed;
  }
  return '“$trimmed”';
}

/// Extracts two uppercase initials from a handle or `#Alias`.
String confessionInitials(String raw) {
  final cleaned = raw.replaceAll('@', '').replaceAll('#', '').trim();
  if (cleaned.isEmpty) return 'UN';
  final parts = cleaned.split(RegExp(r'[_\s]+')).where((p) => p.isNotEmpty).toList();
  if (parts.length >= 2) {
    final first = String.fromCharCodes(parts[0].runes.take(1));
    final second = String.fromCharCodes(parts[1].runes.take(1));
    return '$first$second'.toUpperCase();
  }
  return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
}
