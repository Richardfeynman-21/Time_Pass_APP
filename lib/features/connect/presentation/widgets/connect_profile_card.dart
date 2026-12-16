import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/connect_models.dart';

/// Stitch Liquid Glass Campus Connect profile card with glowing avatar badge,
/// tinted crimson/amber Playfair prompt blocks, multi-hue vibe pills, and
/// encrypted-identity privacy footer.
class ConnectProfileCard extends StatelessWidget {
  const ConnectProfileCard({
    super.key,
    required this.profile,
    required this.onMorePressed,
  });

  final ConnectProfile profile;
  final VoidCallback onMorePressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.16)
        : const Color(0x1A0F172A);
    final handleColor =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);
    final mutedLabelColor =
        isDark ? const Color(0xFF9CA6BA) : const Color(0xFF5B6478);

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[
                  Color(0xEB161926),
                  Color(0xF20C0E16),
                ]
              : const <Color>[
                  Color(0xF2FFFFFF),
                  Color(0xD6FFFFFF),
                ],
        ),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x1A0F172A),
                  blurRadius: 38,
                  spreadRadius: -4,
                  offset: Offset(0, 14),
                ),
                BoxShadow(
                  color: Color(0x0D0F172A),
                  blurRadius: 16,
                  spreadRadius: -2,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Top Identity Row
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              _LiquidAvatarBadge(
                emoji: profile.emoji,
                isDark: isDark,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      profile.handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.plusJakarta(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.25,
                        letterSpacing: -0.3,
                        color: handleColor,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      children: <Widget>[
                        _GenderPill(
                          symbol: profile.genderSymbol,
                          label: profile.genderLabel,
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xxs),
              TrashlyIconButton(
                key: const ValueKey<String>('connect_more_button'),
                icon: Icons.more_horiz,
                semanticLabel: 'Profile options',
                visualSize: 34,
                iconSize: 19,
                iconColor: isDark
                    ? const Color(0xFFB8C0D2)
                    : const Color(0xFF5B6478),
                onPressed: onMorePressed,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Tinted Gradient Editorial Prompt Blocks
          for (var i = 0; i < profile.prompts.length; i++) ...<Widget>[
            _LiquidPromptBlock(
              prompt: profile.prompts[i],
              isDark: isDark,
            ),
            if (i < profile.prompts.length - 1) const SizedBox(height: 12),
          ],
          const SizedBox(height: 14),

          // Vibe & Interests Chips
          Text(
            'VIBE & INTERESTS',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.plusJakarta(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
              color: mutedLabelColor,
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (var i = 0; i < profile.vibeTags.length; i++)
                _LiquidVibeChip(
                  label: profile.vibeTags[i],
                  index: i,
                  isDark: isDark,
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Footer Privacy Shield Line
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : Colors.black.withValues(alpha: 0.07),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: <Widget>[
                Icon(
                  Icons.shield_outlined,
                  size: 14,
                  color: isDark
                      ? const Color(0xFFFF5A65)
                      : const Color(0xFFC81E29),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Real identity encrypted until mutual reveal',
                    style: AppTypography.plusJakarta(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: isDark
                          ? const Color(0xFFA9B2C5)
                          : const Color(0xFF4A5366),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiquidAvatarBadge extends StatelessWidget {
  const _LiquidAvatarBadge({
    required this.emoji,
    required this.isDark,
  });

  final String emoji;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48,
      height: 48,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? const <Color>[Color(0xFFFF4754), Color(0xFF7F1D1D)]
                    : const <Color>[Color(0xFFC81E29), Color(0xFF991B1B)],
              ),
              shape: BoxShape.circle,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.30)
                    : Colors.white.withValues(alpha: 0.75),
                width: 1,
              ),
              boxShadow: isDark
                  ? null
                  : <BoxShadow>[
                      BoxShadow(
                        color: const Color(0xFFE5232F).withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
            ),
            alignment: Alignment.center,
            child: Text(
              emoji,
              style: const TextStyle(fontSize: 22, height: 1.0),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 13,
              height: 13,
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF22C55E) : const Color(0xFF16A34A),
                shape: BoxShape.circle,
                border: Border.all(
                  color: isDark ? const Color(0xFF12141E) : Colors.white,
                  width: 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GenderPill extends StatelessWidget {
  const _GenderPill({
    required this.symbol,
    required this.label,
    required this.isDark,
  });

  final String symbol;
  final String label;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final lower = label.toLowerCase();
    final isIndigo = lower.contains('non') || lower.contains('male') && !lower.contains('female');

    final Color bg;
    final Color border;
    final Color fg;

    if (isIndigo) {
      bg = isDark
          ? const Color(0xFF4F5FD9).withValues(alpha: 0.25)
          : const Color(0xFFEEF2FF);
      border = isDark
          ? const Color(0xFF818CF8).withValues(alpha: 0.35)
          : const Color(0xFFC7D2FE);
      fg = isDark ? const Color(0xFFE0E7FF) : const Color(0xFF3730A3);
    } else {
      bg = isDark
          ? const Color(0xFFEC4899).withValues(alpha: 0.18)
          : const Color(0xFFFCE7F3);
      border = isDark
          ? const Color(0xFFF472B6).withValues(alpha: 0.35)
          : const Color(0xFFF9A8D4);
      fg = isDark ? const Color(0xFFFCE7F3) : const Color(0xFF9D174D);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            symbol,
            style: TextStyle(fontSize: 11, color: fg, height: 1.2),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.plusJakarta(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _LiquidPromptBlock extends StatelessWidget {
  const _LiquidPromptBlock({
    required this.prompt,
    required this.isDark,
  });

  final ConnectPrompt prompt;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final isAmber = prompt.tone == ConnectPromptTone.orange;

    final List<Color> gradientColors;
    final Color borderColor;
    final Color labelColor;

    if (isAmber) {
      gradientColors = isDark
          ? <Color>[
              const Color(0xFFF59E0B).withValues(alpha: 0.16),
              const Color(0xFFF97316).withValues(alpha: 0.06),
              Colors.transparent,
            ]
          : <Color>[
              const Color(0xFFFEF3C7).withValues(alpha: 0.85),
              const Color(0xFFFFFBEB).withValues(alpha: 0.65),
              Colors.white.withValues(alpha: 0.60),
            ];
      borderColor = isDark
          ? const Color(0xFFFBBF24).withValues(alpha: 0.40)
          : const Color(0xFFF59E0B).withValues(alpha: 0.40);
      labelColor = isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E);
    } else {
      gradientColors = isDark
          ? <Color>[
              const Color(0xFFE5232F).withValues(alpha: 0.16),
              const Color(0xFFEC4899).withValues(alpha: 0.07),
              Colors.transparent,
            ]
          : <Color>[
              const Color(0xFFFFE4E6).withValues(alpha: 0.80),
              const Color(0xFFFFF1F2).withValues(alpha: 0.60),
              Colors.white.withValues(alpha: 0.60),
            ];
      borderColor = isDark
          ? const Color(0xFFFF5A65).withValues(alpha: 0.40)
          : const Color(0xFFFB7185).withValues(alpha: 0.40);
      labelColor = isDark ? const Color(0xFFFF7A83) : const Color(0xFFB91C1C);
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(prompt.icon, size: 14, color: labelColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  prompt.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.plusJakarta(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                    color: labelColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            prompt.answer,
            style: AppTypography.playfairQuote(
              fontSize: 19,
              color: isDark ? Colors.white : const Color(0xFF0E1117),
            ),
          ),
        ],
      ),
    );
  }
}

class _LiquidVibeChip extends StatelessWidget {
  const _LiquidVibeChip({
    required this.label,
    required this.index,
    required this.isDark,
  });

  final String label;
  final int index;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final paletteIndex = index % 4;
    final Color bg;
    final Color border;
    final Color fg;

    switch (paletteIndex) {
      case 0:
        bg = isDark
            ? const Color(0xFF4F5FD9).withValues(alpha: 0.20)
            : const Color(0xFFEEF2FF);
        border = isDark
            ? const Color(0xFF818CF8).withValues(alpha: 0.40)
            : const Color(0xFFC7D2FE);
        fg = isDark ? const Color(0xFFE0E7FF) : const Color(0xFF3730A3);
      case 1:
        bg = isDark
            ? const Color(0xFFE5232F).withValues(alpha: 0.20)
            : const Color(0xFFFFE4E6);
        border = isDark
            ? const Color(0xFFFF5A65).withValues(alpha: 0.40)
            : const Color(0xFFFDA4AF);
        fg = isDark ? const Color(0xFFFFE4E6) : const Color(0xFF9F1239);
      case 2:
        bg = isDark
            ? const Color(0xFF10B981).withValues(alpha: 0.18)
            : const Color(0xFFD1FAE5);
        border = isDark
            ? const Color(0xFF34D399).withValues(alpha: 0.35)
            : const Color(0xFF6EE7B7);
        fg = isDark ? const Color(0xFFD1FAE5) : const Color(0xFF065F46);
      default:
        bg = isDark
            ? const Color(0xFFF59E0B).withValues(alpha: 0.18)
            : const Color(0xFFFEF3C7);
        border = isDark
            ? const Color(0xFFFBBF24).withValues(alpha: 0.35)
            : const Color(0xFFFCD34D);
        fg = isDark ? const Color(0xFFFEF3C7) : const Color(0xFF78350F);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.plusJakarta(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: fg,
        ),
      ),
    );
  }
}
