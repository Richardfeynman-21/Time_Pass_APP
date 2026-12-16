import 'dart:async' show FutureOr, unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';
import '../theme/app_spacing.dart';
import 'stitch_toast.dart';
import 'trashly_button.dart';
import 'trashly_icon_button.dart';
import 'trashly_shell_scaffold.dart';
import 'trashly_text_field.dart';

/// Descriptor for a floating ambient feature chip shown on a Coming Soon view.
class ComingSoonChipSpec {
  const ComingSoonChipSpec({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;
}

/// Signature for submitting a feature suggestion from a Coming Soon bottom sheet.
typedef ComingSoonSuggestionCallback = FutureOr<bool> Function({
  required String topic,
  required String targetMentor,
  required String question,
});

/// Session-persistent wishlist state for non-API Coming Soon pages
/// (`alumni_login`, `voice_call`, `video_call`).
class ComingSoonWishlistNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const <String>{};

  void join(String featureKey) {
    if (state.contains(featureKey)) return;
    state = <String>{...state, featureKey};
  }
}

/// Riverpod 3 provider tracking which Coming Soon features the user opted into.
final comingSoonWishlistProvider =
    NotifierProvider<ComingSoonWishlistNotifier, Set<String>>(
  ComingSoonWishlistNotifier.new,
);

/// Opens a keyboard-safe modal bottom sheet for submitting a feature suggestion
/// on any Coming Soon page.
Future<void> showComingSoonSuggestionSheet({
  required BuildContext context,
  ComingSoonSuggestionCallback? onSubmit,
  String title = "Suggest what you'd like to see",
  String topicLabel = 'Feature / Topic',
  String topicHint = 'e.g., Mentorship, Referrals, Coffee Chats',
  String domainLabel = 'Category / Context (optional)',
  String domainHint = 'e.g., Privacy, Quality, Notifications',
  String questionLabel = 'Your Suggestion',
  String questionHint =
      'e.g., 1:1 mock interviews, resume critiques, startup referrals...',
  String emptyErrorText = 'Please enter your suggestion.',
  String submitLabel = 'Submit Suggestion',
  String toastMessage = 'Suggestion submitted! Thanks for your feedback.',
}) {
  final colors = context.trashlyColors;
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadius.cardLarge),
      ),
    ),
    builder: (sheetContext) {
      return _ComingSoonSuggestionSheet(
        onSubmit: onSubmit,
        title: title,
        topicLabel: topicLabel,
        topicHint: topicHint,
        domainLabel: domainLabel,
        domainHint: domainHint,
        questionLabel: questionLabel,
        questionHint: questionHint,
        emptyErrorText: emptyErrorText,
        submitLabel: submitLabel,
        toastMessage: toastMessage,
      );
    },
  );
}

/// Reusable Stitch Coming Soon view matching the Alumni Connect (`AskAlumniTab`)
/// visual language: dotted radial backdrop, 4 tilted ambient chips, emblem
/// card + `WIP` pill, wishlist toggle, and suggestion sheet trigger.
class ComingSoonView extends StatelessWidget {
  const ComingSoonView({
    super.key,
    required this.emblemIcon,
    required this.title,
    required this.description,
    required this.topLeftChip,
    required this.topRightChip,
    required this.bottomLeftChip,
    required this.bottomRightChip,
    this.badgeLabel = 'WIP',
    this.isOnWishlist = false,
    this.onJoinWishlist,
    this.wishlistToastMessage = "You're on the wishlist!",
    this.onOpenSuggestion,
    this.suggestionLabel = "Suggest what you'd like to see",
    this.scrollable = true,
    this.padding = const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.lg,
      AppSpacing.md,
      110,
    ),
  });

  final IconData emblemIcon;
  final String title;
  final String description;
  final ComingSoonChipSpec topLeftChip;
  final ComingSoonChipSpec topRightChip;
  final ComingSoonChipSpec bottomLeftChip;
  final ComingSoonChipSpec bottomRightChip;
  final String badgeLabel;
  final bool isOnWishlist;
  final VoidCallback? onJoinWishlist;
  final String wishlistToastMessage;
  final VoidCallback? onOpenSuggestion;
  final String suggestionLabel;
  final bool scrollable;
  final EdgeInsetsGeometry padding;

  Widget _buildContent(
    BuildContext context, {
    double? minHeight,
  }) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;

    final column = Column(
      mainAxisSize: minHeight != null ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Flexible(
              child: Transform.rotate(
                angle: -0.105,
                child: _AmbientFeatureChip(
                  icon: topLeftChip.icon,
                  label: topLeftChip.label,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.md),
                child: Transform.rotate(
                  angle: 0.105,
                  child: _AmbientFeatureChip(
                    icon: topRightChip.icon,
                    label: topRightChip.label,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                _ComingSoonEmblem(
                  icon: emblemIcon,
                  badgeLabel: badgeLabel,
                ),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineSmall?.copyWith(
                    color: colors.inkPrimary,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  description,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colors.inkMuted,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                _WishlistButton(
                  isOnWishlist: isOnWishlist,
                  onTap: () {
                    if (!isOnWishlist) {
                      onJoinWishlist?.call();
                    }
                    showStitchToast(
                      context,
                      wishlistToastMessage,
                      icon: Icons.check_circle,
                      iconColor: colors.accentGreen,
                    );
                  },
                ),
                if (onOpenSuggestion != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Semantics(
                    button: true,
                    label: suggestionLabel,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: AppRadius.fullAll,
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          onOpenSuggestion?.call();
                        },
                        borderRadius: AppRadius.fullAll,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          child: Center(
                            widthFactor: 1.0,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                                vertical: AppSpacing.xs,
                              ),
                              child: Text(
                                suggestionLabel,
                                textAlign: TextAlign.center,
                                style: textTheme.labelLarge?.copyWith(
                                  color: colors.accentBlue,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Transform.rotate(
                  angle: 0.052,
                  child: _AmbientFeatureChip(
                    icon: bottomLeftChip.icon,
                    label: bottomLeftChip.label,
                    compact: true,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Transform.rotate(
                  angle: -0.052,
                  child: _AmbientFeatureChip(
                    icon: bottomRightChip.icon,
                    label: bottomRightChip.label,
                    compact: true,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );

    if (minHeight != null) {
      return ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: column,
      );
    }
    return column;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget wrapBackdrop(Widget foreground) {
      return Stack(
        children: <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _ComingSoonBackdropPainter(
                    dotColor: isDark
                        ? Colors.white.withValues(alpha: 0.09)
                        : const Color(0xFFD1D5DB),
                    glowColor: isDark
                        ? AppColors.darkBlueAccent.withValues(alpha: 0.10)
                        : AppColors.lightBlueAccent.withValues(alpha: 0.08),
                  ),
                ),
              ),
            ),
          ),
          foreground,
        ],
      );
    }

    if (!scrollable) {
      return wrapBackdrop(
        Padding(
          padding: padding,
          child: _buildContent(context),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight =
            constraints.hasBoundedHeight ? constraints.maxHeight : 520.0;
        final resolvedPadding = padding.resolve(Directionality.of(context));
        final innerMinHeight =
            (maxHeight - resolvedPadding.vertical).clamp(0.0, 900.0);

        return wrapBackdrop(
          SingleChildScrollView(
            padding: padding,
            child: _buildContent(context, minHeight: innerMinHeight),
          ),
        );
      },
    );
  }
}

/// Full-screen Coming Soon page with a sticky top back bar, matching the
/// Alumni Connect (`AskAlumniTab`) layout and wishlist/suggestion UX.
class ComingSoonScreen extends ConsumerWidget {
  const ComingSoonScreen({
    super.key,
    required this.appBarTitle,
    required this.featureKey,
    required this.emblemIcon,
    required this.title,
    required this.description,
    required this.topLeftChip,
    required this.topRightChip,
    required this.bottomLeftChip,
    required this.bottomRightChip,
    this.badgeLabel = 'WIP',
    this.wishlistToastMessage = "You're on the wishlist!",
    this.suggestionTopicHint = 'e.g., Audio quality, Privacy, Notifications',
    this.suggestionDomainLabel = 'Category / Context (optional)',
    this.suggestionDomainHint = 'e.g., Anonymous chats, Mutual reveal',
    this.suggestionQuestionHint = 'Tell us what would make this feature great...',
    this.onSubmitSuggestion,
  });

  final String appBarTitle;
  final String featureKey;
  final IconData emblemIcon;
  final String title;
  final String description;
  final ComingSoonChipSpec topLeftChip;
  final ComingSoonChipSpec topRightChip;
  final ComingSoonChipSpec bottomLeftChip;
  final ComingSoonChipSpec bottomRightChip;
  final String badgeLabel;
  final String wishlistToastMessage;
  final String suggestionTopicHint;
  final String suggestionDomainLabel;
  final String suggestionDomainHint;
  final String suggestionQuestionHint;
  final ComingSoonSuggestionCallback? onSubmitSuggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final isOnWishlist =
        ref.watch(comingSoonWishlistProvider).contains(featureKey);

    return Scaffold(
      backgroundColor: colors.canvas,
      resizeToAvoidBottomInset: true,
      body: Column(
        children: <Widget>[
          Container(
            decoration: BoxDecoration(
              color: colors.canvas.withValues(alpha: 0.95),
              border: Border(
                bottom: BorderSide(color: colors.border, width: 1),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox(
                  height: 56,
                  child: Row(
                    children: <Widget>[
                      TrashlyIconButton(
                        icon: Icons.arrow_back_ios_new,
                        semanticLabel: 'Back',
                        iconSize: 20,
                        iconColor: colors.inkPrimary,
                        onPressed: () =>
                            unawaited(Navigator.of(context).maybePop()),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          appBarTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.inkPrimary,
                          ),
                        ),
                      ),
                      const TrashlyThemeToggleButton(),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ComingSoonView(
                    emblemIcon: emblemIcon,
                    badgeLabel: badgeLabel,
                    title: title,
                    description: description,
                    topLeftChip: topLeftChip,
                    topRightChip: topRightChip,
                    bottomLeftChip: bottomLeftChip,
                    bottomRightChip: bottomRightChip,
                    isOnWishlist: isOnWishlist,
                    onJoinWishlist: () => ref
                        .read(comingSoonWishlistProvider.notifier)
                        .join(featureKey),
                    wishlistToastMessage: wishlistToastMessage,
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.xl,
                    ),
                    onOpenSuggestion: () {
                      unawaited(
                        showComingSoonSuggestionSheet(
                          context: context,
                          onSubmit: onSubmitSuggestion,
                          topicHint: suggestionTopicHint,
                          domainLabel: suggestionDomainLabel,
                          domainHint: suggestionDomainHint,
                          questionHint: suggestionQuestionHint,
                        ),
                      );
                    },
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

class _AmbientFeatureChip extends StatelessWidget {
  const _AmbientFeatureChip({
    required this.icon,
    required this.label,
    this.compact = false,
  });

  final IconData icon;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return ExcludeSemantics(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 12,
          vertical: compact ? 6 : 8,
        ),
        decoration: BoxDecoration(
          color: colors.cardSurface.withValues(alpha: 0.92),
          borderRadius: AppRadius.inputAll,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : colors.border,
            width: 1,
          ),
          boxShadow: isDark
              ? null
              : <BoxShadow>[
                  BoxShadow(
                    color: AppColors.lightInkPrimary.withValues(alpha: 0.04),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: compact ? 14 : 15,
              color: colors.accentBlue,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (textTheme.labelSmall ?? const TextStyle(fontSize: 11))
                    .copyWith(
                  color: colors.inkMuted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ComingSoonEmblem extends StatelessWidget {
  const _ComingSoonEmblem({
    required this.icon,
    required this.badgeLabel,
  });

  final IconData icon;
  final String badgeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Container(
          width: 144,
          height: 144,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: AppRadius.cardXlAll,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : colors.border,
              width: 1,
            ),
            boxShadow: isDark
                ? null
                : <BoxShadow>[
                    BoxShadow(
                      color: AppColors.lightInkPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.inputAll,
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? <Color>[
                              AppColors.darkBlueSoft,
                              AppColors.darkBlueTint,
                              colors.cardSurface,
                            ]
                          : const <Color>[
                              Color(0xFFE0ECFF),
                              Color(0xFFF0F5FF),
                              Color(0xFFFFFFFF),
                            ],
                    ),
                  ),
                ),
                CustomPaint(
                  painter: _EmblemOrbitPainter(
                    accentColor: colors.accentBlue,
                    secondaryColor:
                        isDark ? AppColors.darkPurple : AppColors.lightPurple,
                  ),
                ),
                Center(
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: colors.cardSurface.withValues(alpha: 0.94),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colors.accentBlue.withValues(alpha: 0.25),
                        width: 1.5,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: colors.accentBlue.withValues(alpha: 0.16),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      icon,
                      size: 30,
                      color: colors.accentBlue,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          bottom: -8,
          right: 8,
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 2,
            ),
            decoration: BoxDecoration(
              color: colors.cardSurface,
              borderRadius: AppRadius.fullAll,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : colors.border,
                width: 1,
              ),
              boxShadow: isDark
                  ? null
                  : <BoxShadow>[
                      BoxShadow(
                        color: AppColors.lightInkPrimary.withValues(alpha: 0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
            ),
            child: Text(
              badgeLabel,
              style: (textTheme.labelSmall ??
                      const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ))
                  .copyWith(
                color: colors.inkPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _WishlistButton extends StatelessWidget {
  const _WishlistButton({
    required this.isOnWishlist,
    required this.onTap,
  });

  final bool isOnWishlist;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final successFg = isDark ? AppColors.darkEmerald : AppColors.lightEmerald;
    final bg = isOnWishlist ? colors.accentGreenTint : colors.primaryAction;
    final fg = isOnWishlist ? successFg : colors.onPrimaryAction;
    final border = isOnWishlist ? Border.all(color: successFg, width: 1) : null;

    void handleTap() {
      unawaited(HapticFeedback.lightImpact());
      onTap();
    }

    return Semantics(
      button: true,
      toggled: isOnWishlist,
      label: isOnWishlist ? "You're on the list" : 'Notify me / I want this',
      child: Material(
        color: Colors.transparent,
        borderRadius: AppRadius.fullAll,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: handleTap,
          borderRadius: AppRadius.fullAll,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
            constraints: const BoxConstraints(
              minWidth: double.infinity,
              minHeight: AppSpacing.minTouchTarget,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: AppRadius.fullAll,
              border: border,
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: Row(
                key: ValueKey<bool>(isOnWishlist),
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    isOnWishlist
                        ? Icons.check_circle
                        : Icons.notifications_active_outlined,
                    size: 18,
                    color: fg,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Text(
                      isOnWishlist
                          ? "You're on the list"
                          : 'Notify me / I want this',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (textTheme.labelLarge ??
                              const TextStyle(
                                fontSize: 14,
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
          ),
        ),
      ),
    );
  }
}

class _ComingSoonBackdropPainter extends CustomPainter {
  const _ComingSoonBackdropPainter({
    required this.dotColor,
    required this.glowColor,
  });

  final Color dotColor;
  final Color glowColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final glowCenter = Offset(size.width * 0.5, size.height * 0.28);
    final glowRadius = size.shortestSide * 0.65;
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[glowColor, glowColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromCircle(center: glowCenter, radius: glowRadius));
    canvas.drawRect(Offset.zero & size, glowPaint);

    const step = 22.0;
    final dotPaint = Paint()
      ..color = dotColor
      ..style = PaintingStyle.fill;

    for (var y = 11.0; y < size.height; y += step) {
      for (var x = 11.0; x < size.width; x += step) {
        canvas.drawCircle(Offset(x, y), 1.0, dotPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ComingSoonBackdropPainter oldDelegate) {
    return dotColor != oldDelegate.dotColor ||
        glowColor != oldDelegate.glowColor;
  }
}

class _EmblemOrbitPainter extends CustomPainter {
  const _EmblemOrbitPainter({
    required this.accentColor,
    required this.secondaryColor,
  });

  final Color accentColor;
  final Color secondaryColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final ringPaint = Paint()
      ..color = accentColor.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    canvas.drawCircle(center, size.width * 0.36, ringPaint);
    canvas.drawCircle(center, size.width * 0.48, ringPaint);

    final nodeOffsets = <Offset>[
      Offset(size.width * 0.22, size.height * 0.25),
      Offset(size.width * 0.78, size.height * 0.26),
      Offset(size.width * 0.20, size.height * 0.76),
      Offset(size.width * 0.80, size.height * 0.75),
    ];

    final linePaint = Paint()
      ..color = accentColor.withValues(alpha: 0.20)
      ..strokeWidth = 1.2;

    for (final pt in nodeOffsets) {
      canvas.drawLine(center, pt, linePaint);
    }

    final nodeFill = Paint()..color = accentColor;
    final altFill = Paint()..color = secondaryColor;
    for (var i = 0; i < nodeOffsets.length; i++) {
      canvas.drawCircle(
        nodeOffsets[i],
        4.5,
        i.isEven ? nodeFill : altFill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _EmblemOrbitPainter oldDelegate) {
    return accentColor != oldDelegate.accentColor ||
        secondaryColor != oldDelegate.secondaryColor;
  }
}

class _ComingSoonSuggestionSheet extends StatefulWidget {
  const _ComingSoonSuggestionSheet({
    required this.onSubmit,
    required this.title,
    required this.topicLabel,
    required this.topicHint,
    required this.domainLabel,
    required this.domainHint,
    required this.questionLabel,
    required this.questionHint,
    required this.emptyErrorText,
    required this.submitLabel,
    required this.toastMessage,
  });

  final ComingSoonSuggestionCallback? onSubmit;
  final String title;
  final String topicLabel;
  final String topicHint;
  final String domainLabel;
  final String domainHint;
  final String questionLabel;
  final String questionHint;
  final String emptyErrorText;
  final String submitLabel;
  final String toastMessage;

  @override
  State<_ComingSoonSuggestionSheet> createState() =>
      _ComingSoonSuggestionSheetState();
}

class _ComingSoonSuggestionSheetState
    extends State<_ComingSoonSuggestionSheet> {
  final TextEditingController _topicController = TextEditingController();
  final TextEditingController _mentorController = TextEditingController();
  final TextEditingController _questionController = TextEditingController();
  String? _questionError;

  bool _isSubmitting = false;

  @override
  void dispose() {
    _topicController.dispose();
    _mentorController.dispose();
    _questionController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final questionText = _questionController.text.trim();
    if (questionText.isEmpty) {
      setState(() {
        _questionError = widget.emptyErrorText;
      });
      return;
    }

    setState(() => _isSubmitting = true);
    final accepted = widget.onSubmit == null
        ? true
        : await widget.onSubmit!(
            topic: _topicController.text,
            targetMentor: _mentorController.text,
            question: questionText,
          );

    if (!mounted) return;
    setState(() => _isSubmitting = false);
    if (accepted) {
      Navigator.of(context).pop();
      showStitchToast(
        context,
        widget.toastMessage,
        icon: Icons.check_circle,
        iconColor: context.trashlyColors.accentGreen,
      );
    } else {
      setState(() {
        _questionError = 'Could not submit suggestion. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final textTheme = Theme.of(context).textTheme;
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsetsBottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: AppRadius.fullAll,
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      widget.title,
                      style: textTheme.titleMedium?.copyWith(
                        color: colors.inkPrimary,
                      ),
                    ),
                  ),
                  TrashlyIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Close suggestion sheet',
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      TrashlyTextField(
                        controller: _topicController,
                        label: widget.topicLabel,
                        hintText: widget.topicHint,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TrashlyTextField(
                        controller: _mentorController,
                        label: widget.domainLabel,
                        hintText: widget.domainHint,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TrashlyTextField(
                        controller: _questionController,
                        label: widget.questionLabel,
                        hintText: widget.questionHint,
                        minLines: 3,
                        maxLines: 5,
                        errorText: _questionError,
                        onChanged: (_) {
                          if (_questionError != null) {
                            setState(() {
                              _questionError = null;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              TrashlyButton(
                label: widget.submitLabel,
                isExpanded: true,
                isLoading: _isSubmitting,
                onPressed: () => unawaited(_submit()),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
