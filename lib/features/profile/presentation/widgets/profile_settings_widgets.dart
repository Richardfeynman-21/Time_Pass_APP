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
  });

  final int matchesCount;
  final int postsCount;
  final int confessionsCount;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: IntrinsicHeight(
        child: Row(
          children: <Widget>[
            Expanded(
              child: _StatCell(
                value: matchesCount.toString(),
                label: 'Matches',
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: colors.divider),
            Expanded(
              child: _StatCell(
                value: postsCount.toString(),
                label: 'Posts',
              ),
            ),
            VerticalDivider(width: 1, thickness: 1, color: colors.divider),
            Expanded(
              child: _StatCell(
                value: confessionsCount.toString(),
                label: 'Confessions',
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
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final numStyle = AppTypography.tabular(
      (textTheme.titleMedium ?? const TextStyle(fontSize: 17))
          .copyWith(color: colors.inkPrimary),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxs,
        vertical: AppSpacing.xxs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
    );
  }
}

/// `My Deck` card with 3-card stacked preview and `Change deck` CTA.
class ProfileDeckPreviewCard extends StatelessWidget {
  const ProfileDeckPreviewCard({
    super.key,
    required this.profile,
    required this.preset,
    required this.onChangeDeck,
  });

  final UserProfileState profile;
  final MatchDeckPreset preset;
  final VoidCallback onChangeDeck;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final subtle = ProfileStyleTokens.subtleSurface(context);
    final accentSoft = ProfileStyleTokens.accentSoftFill(context);
    final accentFg = ProfileStyleTokens.accentText(context);
    final hasDeck = profile.hasConfiguredDeck;
    final isLive = profile.isDeckLive;
    final statusBg = !hasDeck ? subtle : accentSoft;
    final statusFg = !hasDeck ? colors.inkMuted : accentFg;
    final statusIcon = !hasDeck
        ? Icons.layers_clear_outlined
        : (isLive ? Icons.visibility : Icons.visibility_off);
    final statusLabel = !hasDeck
        ? 'Not created yet'
        : (isLive ? 'Live in Match Deck' : 'Paused in Match Deck');

    return Container(
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: AppRadius.cardXlAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Text(
                'My Deck',
                style: textTheme.titleMedium?.copyWith(color: colors.inkPrimary),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: statusBg,
                  borderRadius: AppRadius.fullAll,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      statusIcon,
                      size: 13,
                      color: statusFg,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    Text(
                      statusLabel,
                      style: textTheme.labelSmall?.copyWith(
                        color: statusFg,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'This is the card stack others see when swiping in Campus Connect.',
            style: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
          ),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 0,
                  child: Transform.rotate(
                    angle: 2.5 * math.pi / 180,
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: subtle,
                        borderRadius: AppRadius.inputAll,
                        border: Border.all(color: colors.border, width: 1),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 10,
                  right: 10,
                  bottom: 6,
                  child: Transform.rotate(
                    angle: -1.5 * math.pi / 180,
                    child: Container(
                      height: 64,
                      decoration: BoxDecoration(
                        color: colors.cardSurface,
                        borderRadius: AppRadius.inputAll,
                        border: Border.all(color: colors.border, width: 1),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Material(
                    color: subtle,
                    borderRadius: AppRadius.inputAll,
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: onChangeDeck,
                      borderRadius: AppRadius.inputAll,
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: AppRadius.inputAll,
                          border: Border.all(color: colors.border, width: 1),
                        ),
                        padding: const EdgeInsets.all(AppSpacing.md),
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
                                    borderRadius: AppRadius.mdAll,
                                    border: Border.all(
                                      color: colors.border,
                                      width: 1,
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: hasDeck && preset.emoji.trim().isNotEmpty
                                      ? Text(
                                          preset.emoji,
                                          style: const TextStyle(fontSize: 18),
                                        )
                                      : Icon(
                                          Icons.style_outlined,
                                          size: 18,
                                          color: hasDeck
                                              ? accentFg
                                              : colors.inkMuted,
                                        ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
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
                                        style: textTheme.bodyMedium?.copyWith(
                                          color: colors.inkPrimary,
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      Text(
                                        !hasDeck
                                            ? 'Build your card for Campus Connect'
                                            : (profile.vibeChips.isEmpty
                                                ? 'Campus Connect card'
                                                : '${profile.vibeChips.length} vibe${profile.vibeChips.length == 1 ? '' : 's'} · Campus Connect'),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.labelSmall?.copyWith(
                                          color: colors.inkMuted,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.style,
                                  size: 18,
                                  color: hasDeck ? accentFg : colors.inkMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Container(
                              decoration: BoxDecoration(
                                color: colors.cardSurface,
                                borderRadius: AppRadius.mdAll,
                                border: Border.all(
                                  color: colors.border,
                                  width: 1,
                                ),
                              ),
                              padding: const EdgeInsets.all(AppSpacing.sm),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    (profile.leadPromptLabel.trim().isEmpty
                                            ? 'Lead prompt'
                                            : profile.leadPromptLabel)
                                        .toUpperCase(),
                                    style: textTheme.labelSmall?.copyWith(
                                      color:
                                          hasDeck ? accentFg : colors.inkMuted,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.xxs),
                                  Text(
                                    profile.leadPromptAnswer.trim().isEmpty
                                        ? (hasDeck
                                            ? 'Tap Edit my deck below to customize your Campus Connect card.'
                                            : 'Tap Create my deck below to set up your Campus Connect card.')
                                        : profile.leadPromptAnswer,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: profile.leadPromptAnswer
                                              .trim()
                                              .isEmpty
                                          ? colors.inkMuted
                                          : colors.inkPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (profile.vibeChips.isNotEmpty) ...<Widget>[
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: AppSpacing.xs,
                                runSpacing: AppSpacing.xs,
                                children: profile.vibeChips
                                    .map(
                                      (chip) => Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: AppSpacing.xs,
                                          vertical: AppSpacing.xxs,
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
                                          style: textTheme.labelSmall?.copyWith(
                                            color: colors.inkMuted,
                                            fontWeight: FontWeight.w500,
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
          const SizedBox(height: AppSpacing.md),
          ProfileCtaButton(
            label: hasDeck ? 'Edit my deck' : 'Create my deck',
            icon: hasDeck ? Icons.edit_outlined : Icons.add_circle_outline,
            backgroundColor: colors.inkPrimary,
            foregroundColor: colors.canvas,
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

/// Bottom `Log out` and separated destructive `Delete account` actions.
class ProfileAccountFooter extends StatelessWidget {
  const ProfileAccountFooter({
    super.key,
    required this.onLogout,
    required this.onDeleteAccount,
  });

  final VoidCallback onLogout;
  final VoidCallback onDeleteAccount;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        ProfileGroupedListCard(
          children: <Widget>[
            ProfileSettingsTile(
              icon: Icons.logout,
              title: 'Log out',
              onTap: onLogout,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Divider(height: 1, thickness: 1, color: colors.divider),
        const SizedBox(height: AppSpacing.md),
        Material(
          color: colors.accentRedTint,
          shape: RoundedRectangleBorder(
            borderRadius: AppRadius.inputAll,
            side: BorderSide(color: colors.accentRedBorder, width: 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              unawaited(HapticFeedback.mediumImpact());
              onDeleteAccount();
            },
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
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
                        color: colors.cardSurface,
                        borderRadius: AppRadius.mdAll,
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.delete_forever,
                        size: 20,
                        color: colors.error,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            'Delete account',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: colors.error,
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            'Permanently erase profile, matches & posts',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium?.copyWith(
                              color: colors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Icon(Icons.chevron_right, size: 20, color: colors.error),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
