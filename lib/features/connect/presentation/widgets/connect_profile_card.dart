import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../domain/models/connect_models.dart';

/// Stitch Campus Connect profile card with emoji avatar, verified badge,
/// Playfair editorial prompts, vibe chips, and privacy footer ribbon.
class ConnectProfileCard extends StatelessWidget {
  const ConnectProfileCard({
    super.key,
    required this.profile,
    required this.onMorePressed,
    this.hasWaved = false,
  });

  final ConnectProfile profile;
  final VoidCallback onMorePressed;
  final bool hasWaved;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder = isDark ? AppColors.darkBorder : const Color(0xFFF5F5F4);
    final dividerColor =
        isDark ? AppColors.darkBorder : const Color(0xFFF5F5F4);
    final handleColor =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final mutedLabelColor =
        isDark ? AppColors.darkInkMuted : const Color(0xFFA8A29E);
    final verifiedDotColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;

    return Container(
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cardBorder, width: 1),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x1418181B),
                  blurRadius: 36,
                  spreadRadius: -4,
                  offset: Offset(0, 12),
                ),
                BoxShadow(
                  color: Color(0x0A18181B),
                  blurRadius: 16,
                  spreadRadius: -2,
                  offset: Offset(0, 4),
                ),
              ],
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          // Profile Header: Emoji Avatar + Verified Dot + Handle + Gender Pill + Menu
          Container(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: dividerColor, width: 1),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                _EmojiAvatarBox(
                  emoji: profile.emoji,
                  verifiedDotColor: verifiedDotColor,
                  ringColor: cardBg,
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
                          fontSize: 17,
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
                          if (hasWaved) _WavedPill(isDark: isDark),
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
                  visualSize: 32,
                  iconSize: 19,
                  iconColor: isDark
                      ? AppColors.darkInkMuted
                      : const Color(0xFFA8A29E),
                  onPressed: onMorePressed,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          // Editorial Prompt Cards
          for (var i = 0; i < profile.prompts.length; i++) ...<Widget>[
            _EditorialPromptCard(
              prompt: profile.prompts[i],
              isDark: isDark,
            ),
            if (i < profile.prompts.length - 1)
              const SizedBox(height: AppSpacing.md),
          ],
          const SizedBox(height: AppSpacing.md),
          // Vibe & Interests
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
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: profile.vibeTags
                .map((tag) => _VibeChip(label: tag, isDark: isDark))
                .toList(growable: false),
          ),
          const SizedBox(height: AppSpacing.md),
          // Privacy Footer Ribbon
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkSurfaceRecessed
                  : const Color(0xCCF5F5F4),
              borderRadius: AppRadius.mdAll,
              border: Border.all(
                color: isDark ? AppColors.darkBorder : const Color(0x80E7E5E4),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  Icons.shield_outlined,
                  size: 15,
                  color: isDark
                      ? AppColors.darkInkMuted
                      : const Color(0xFF78716C),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  child: Text(
                    'Real identity encrypted until mutual reveal',
                    textAlign: TextAlign.center,
                    style: AppTypography.plusJakarta(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.1,
                      color: isDark
                          ? AppColors.darkInkSecondary
                          : const Color(0xFF57534E),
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

class _EmojiAvatarBox extends StatelessWidget {
  const _EmojiAvatarBox({
    required this.emoji,
    required this.verifiedDotColor,
    required this.ringColor,
    required this.isDark,
  });

  final String emoji;
  final Color verifiedDotColor;
  final Color ringColor;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: isDark
                  ? null
                  : const LinearGradient(
                      begin: Alignment.bottomLeft,
                      end: Alignment.topRight,
                      colors: <Color>[
                        Color(0xFFFEF3C7),
                        Color(0xFFFFF1F2),
                        Color(0xFFFFEDD5),
                      ],
                    ),
              color: isDark ? AppColors.darkSurfaceRecessed : null,
              borderRadius: AppRadius.inputAll,
              border: Border.all(
                color: isDark ? AppColors.darkBorder : const Color(0x99FDE68A),
                width: 1,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              emoji,
              style: const TextStyle(fontSize: 24, height: 1.0),
            ),
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                color: verifiedDotColor,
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
    final bg = isDark ? AppColors.darkRedTint : const Color(0xFFFDF2F8);
    final border =
        isDark ? AppColors.darkRedTintBorder : const Color(0xFFFBCFE8);
    final fg = isDark ? AppColors.darkRedText : const Color(0xFFDB2777);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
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
            style: TextStyle(fontSize: 12, color: fg, height: 1.2),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: AppTypography.plusJakarta(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _WavedPill extends StatelessWidget {
  const _WavedPill({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? AppColors.darkBlueSoft : AppColors.lightBlueSoft;
    final border = isDark ? AppColors.darkBlueTint : const Color(0xFFBFDBFE);
    final fg = isDark ? AppColors.darkBlueAccent : AppColors.lightBlueAccent;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        'Waved 👋',
        style: AppTypography.plusJakarta(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _EditorialPromptCard extends StatelessWidget {
  const _EditorialPromptCard({
    required this.prompt,
    required this.isDark,
  });

  final ConnectPrompt prompt;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final Color iconColor;
    final Color labelColor;

    switch (prompt.tone) {
      case ConnectPromptTone.blue:
        iconColor =
            isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;
        labelColor = iconColor;
      case ConnectPromptTone.orange:
        iconColor = isDark ? AppColors.darkRedText : AppColors.lightAmber;
        labelColor = isDark
            ? AppColors.darkRedText
            : const Color(0xCCB45309);
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: isDark
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  Color(0xFFFAFAF9),
                  Color(0x99F5F5F4),
                ],
              ),
        color: isDark ? AppColors.darkSurfaceRecessed : null,
        borderRadius: AppRadius.inputAll,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : const Color(0x80E7E5E4),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(prompt.icon, size: 14, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  prompt.label.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.plusJakarta(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: labelColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            prompt.answer,
            style: AppTypography.playfairQuote(
              fontSize: 18,
              color:
                  isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk,
            ),
          ),
        ],
      ),
    );
  }
}

class _VibeChip extends StatelessWidget {
  const _VibeChip({
    required this.label,
    required this.isDark,
  });

  final String label;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceRecessed : AppColors.lightSurface,
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark ? AppColors.darkBorder : const Color(0xCCE7E5E4),
          width: 1,
        ),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                BoxShadow(
                  color: Color(0x08000000),
                  blurRadius: 3,
                  offset: Offset(0, 1),
                ),
              ],
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.plusJakarta(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: isDark ? AppColors.darkInkSecondary : const Color(0xFF44403C),
        ),
      ),
    );
  }
}
