import 'dart:async' show unawaited;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../domain/models/profile_models.dart';
import 'profile_shared_widgets.dart';

/// Top avatar with camera edit badge matching Stitch `Profile & Settings`.
class ProfileAvatarHeader extends StatelessWidget {
  const ProfileAvatarHeader({
    super.key,
    required this.emoji,
    required this.handle,
    required this.onTapEdit,
  });

  final String emoji;
  final String handle;
  final VoidCallback onTapEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final accent = ProfileStyleTokens.accentSolid(context);
    final displayEmoji = emoji.trim().isEmpty ? '☕' : emoji.trim();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Semantics(
        button: true,
        label: 'Edit profile photo for $handle',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              onTapEdit();
            },
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: SizedBox(
                width: 96,
                height: 96,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: <Widget>[
                    Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        color: ProfileStyleTokens.subtleSurface(context),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.darkPrimaryAccent
                              : AppColors.lightBrandRed,
                          width: 2.5,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        displayEmoji,
                        textAlign: TextAlign.center,
                        strutStyle: const StrutStyle(
                          fontSize: 40,
                          height: 1.0,
                          forceStrutHeight: true,
                        ),
                        style: const TextStyle(
                          fontSize: 40,
                          height: 1.0,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: colors.canvas, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.photo_camera,
                          size: 16,
                          color: AppColors.darkInkPrimary,
                        ),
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
  }
}

/// Three-column profile stats card (`Matches`, `Posts`, `Confessions`).
class ProfileStatsRow extends StatelessWidget {
  const ProfileStatsRow({
    super.key,
    required this.matchesCount,
    required this.postsCount,
    required this.confessionsCount,
    this.onTapMatches,
    this.onTapPosts,
    this.onTapConfessions,
  });

  final int matchesCount;
  final int postsCount;
  final int confessionsCount;
  final VoidCallback? onTapMatches;
  final VoidCallback? onTapPosts;
  final VoidCallback? onTapConfessions;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            Expanded(
              child: _StatCell(
                value: matchesCount.toString(),
                label: 'Matches',
                onTap: onTapMatches,
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: colors.divider),
            Expanded(
              child: _StatCell(
                value: postsCount.toString(),
                label: 'Posts',
                onTap: onTapPosts,
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: colors.divider),
            Expanded(
              child: _StatCell(
                value: confessionsCount.toString(),
                label: 'Confessions',
                onTap: onTapConfessions,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.value,
    required this.label,
    this.onTap,
  });

  final String value;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final numStyle = AppTypography.tabular(
      (textTheme.titleMedium ?? const TextStyle(fontSize: 17))
          .copyWith(color: colors.inkPrimary),
    );

    final cellContent = ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSpacing.minTouchTarget,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xxs,
          vertical: AppSpacing.xxs,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: numStyle,
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.labelSmall?.copyWith(color: colors.inkMuted),
            ),
          ],
        ),
      ),
    );

    if (onTap == null) {
      return cellContent;
    }

    return Semantics(
      button: true,
      label: 'View $label',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: ValueKey<String>('profile_stat_${label.toLowerCase()}'),
          onTap: onTap,
          borderRadius: AppRadius.inputAll,
          child: cellContent,
        ),
      ),
    );
  }
}

/// `My Deck` card with stacked preview and accent action pill matching the
/// Stitch Profile & Settings design in Light and Dark modes.
class ProfileDeckPreviewCard extends StatelessWidget {
  const ProfileDeckPreviewCard({
    super.key,
    required this.profile,
    required this.preset,
    required this.onChangeDeck,
    this.isGenderLocked = false,
  });

  final UserProfileState profile;
  final MatchDeckPreset preset;
  final VoidCallback onChangeDeck;
  final bool isGenderLocked;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtle = ProfileStyleTokens.subtleSurface(context);
    final accentSoft = ProfileStyleTokens.accentSoftFill(context);
    final accentFg = ProfileStyleTokens.accentText(context);
    final accentSolid = ProfileStyleTokens.accentSolid(context);
    final hasDeck = profile.hasConfiguredDeck;
    final isLive = profile.isDeckLive;
    final activeBadge = !isGenderLocked && hasDeck;
    final statusBg = activeBadge ? accentSoft : subtle;
    final statusFg = activeBadge ? accentFg : colors.inkMuted;
    final statusBorder = activeBadge
        ? accentFg.withValues(alpha: isDark ? 0.30 : 0.22)
        : colors.border;
    final statusIcon = isGenderLocked
        ? Icons.lock_outline
        : (!hasDeck
            ? Icons.layers_clear_outlined
            : (isLive ? Icons.visibility : Icons.visibility_off));
    final statusLabel = isGenderLocked
        ? 'Gender required'
        : (!hasDeck
            ? 'Not created'
            : (isLive ? 'Live' : 'Paused'));

    final activePromptCount = (profile.leadPromptAnswer.trim().isNotEmpty ? 1 : 0) +
        (profile.secondPromptAnswer.trim().isNotEmpty ? 1 : 0);
    final metaLine = !hasDeck
        ? 'Build your card for Campus Connect'
        : (activePromptCount > 0
            ? '$activePromptCount prompt${activePromptCount == 1 ? '' : 's'} active'
            : (profile.vibeChips.isEmpty
                ? 'Campus Connect card'
                : '${profile.vibeChips.length} vibe${profile.vibeChips.length == 1 ? '' : 's'} active'));

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Header Row: "My Deck" + Status Pill | "Campus Connect"
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      'My Deck',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: colors.inkPrimary,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusBg,
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(color: statusBorder, width: 1),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            statusIcon,
                            size: 12,
                            color: statusFg,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              statusLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: statusFg,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                'Campus Connect',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: colors.inkMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Stack-Style Preview (rotated back card + front active deck card)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                // Back rotated card
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 0,
                  child: Transform.rotate(
                    angle: 2.0 * math.pi / 180,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: subtle,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: colors.border, width: 1),
                      ),
                    ),
                  ),
                ),
                // Front active deck card
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: subtle,
                    borderRadius: BorderRadius.circular(16),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onChangeDeck,
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: colors.border, width: 1),
                        ),
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: colors.cardSurface,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: hasDeck && preset.emoji.trim().isNotEmpty
                                      ? Text(
                                          preset.emoji,
                                          style: const TextStyle(fontSize: 16),
                                        )
                                      : Icon(
                                          Icons.style_outlined,
                                          size: 18,
                                          color: hasDeck
                                              ? accentFg
                                              : colors.inkMuted,
                                        ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        !hasDeck
                                            ? 'No deck created yet'
                                            : (preset.title.isEmpty
                                                ? 'Custom Deck'
                                                : preset.title),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: colors.inkPrimary,
                                        ),
                                      ),
                                      Text(
                                        metaLine,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: colors.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  Icons.style,
                                  size: 18,
                                  color: hasDeck ? accentFg : colors.inkMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Container(
                              decoration: BoxDecoration(
                                color: colors.cardSurface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: colors.border,
                                  width: 1,
                                ),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    (profile.leadPromptLabel.trim().isEmpty
                                            ? 'Lead prompt'
                                            : profile.leadPromptLabel)
                                        .toUpperCase(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                      color:
                                          hasDeck ? accentFg : colors.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    profile.leadPromptAnswer.trim().isEmpty
                                        ? (hasDeck
                                            ? 'Tap Edit my deck below to customize your Campus Connect card.'
                                            : 'Tap Create my deck below to set up your Campus Connect card.')
                                        : profile.leadPromptAnswer,
                                    style: profile.leadPromptAnswer
                                            .trim()
                                            .isEmpty
                                        ? textTheme.bodySmall?.copyWith(
                                            color: colors.inkMuted,
                                          )
                                        : AppTypography.playfairQuote(
                                            fontSize: 15,
                                            color: colors.inkPrimary,
                                          ).copyWith(
                                            fontWeight: FontWeight.w600,
                                            height: 1.3,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                            if (profile.vibeChips.isNotEmpty) ...<Widget>[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: profile.vibeChips
                                    .map(
                                      (chip) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: colors.cardSurface,
                                          borderRadius: AppRadius.fullAll,
                                          border: Border.all(
                                            color: colors.border,
                                            width: 1,
                                          ),
                                        ),
                                        child: Text(
                                          chip,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w500,
                                            color: colors.inkMuted,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(growable: false),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ProfileCtaButton(
            label: hasDeck ? 'Edit my deck' : 'Create my deck',
            icon: hasDeck ? Icons.swap_horiz : Icons.add_circle_outline,
            backgroundColor: accentSolid,
            foregroundColor: ProfileStyleTokens.onAccentSolid(),
            onPressed: onChangeDeck,
          ),
        ],
      ),
    );
  }
}

/// Grouped container for Stitch settings tiles.
class ProfileGroupedListCard extends StatelessWidget {
  const ProfileGroupedListCard({
    super.key,
    required this.children,
  });

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          for (var i = 0; i < children.length; i++) ...<Widget>[
            children[i],
            if (i < children.length - 1)
              Divider(height: 1, thickness: 1, color: colors.divider),
          ],
        ],
      ),
    );
  }
}

/// Whole-row tappable settings row matching Stitch (`minHeight: 60`).
class ProfileSettingsTile extends StatelessWidget {
  const ProfileSettingsTile({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        highlightColor: colors.surfacePressed.withValues(alpha: 0.4),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 60),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: ProfileStyleTokens.subtleSurface(context),
                    borderRadius: AppRadius.mdAll,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 20, color: colors.inkPrimary),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(Icons.chevron_right, size: 20, color: colors.inkMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Bottom `Log out` action card on the main Profile & Settings screen.
class ProfileAccountFooter extends StatelessWidget {
  const ProfileAccountFooter({
    super.key,
    required this.onLogout,
  });

  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ProfileGroupedListCard(
      children: <Widget>[
        ProfileSettingsTile(
          icon: Icons.logout,
          title: 'Log out',
          onTap: onLogout,
        ),
      ],
    );
  }
}
