import 'dart:async' show FutureOr, unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/coming_soon_view.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../domain/models/campus_models.dart';

/// Signature for submitting a new alumni mentorship question or suggestion.
typedef SubmitAlumniQuestionCallback = FutureOr<bool> Function({
  required String topic,
  required String targetMentor,
  required String question,
});

/// Opens a keyboard-safe modal bottom sheet for submitting an alumni feature
/// suggestion or mentorship question.
Future<void> showAskAlumniComposerSheet({
  required BuildContext context,
  required SubmitAlumniQuestionCallback onSubmit,
  String title = "Suggest what you'd like to see",
  String questionLabel = 'Your Suggestion',
  String questionHint =
      'e.g., 1:1 mock interviews, resume critiques, startup referrals...',
  String submitLabel = 'Submit Suggestion',
  String toastMessage = 'Suggestion submitted! Thanks for your feedback.',
}) {
  return showComingSoonSuggestionSheet(
    context: context,
    onSubmit: onSubmit,
    title: title,
    topicLabel: 'Feature / Topic',
    topicHint: 'e.g., Mentorship, Referrals, Coffee Chats',
    domainLabel: 'Alumni Domain (optional)',
    domainHint: 'e.g., Software, Hardware, Core, Grad School',
    questionLabel: questionLabel,
    questionHint: questionHint,
    submitLabel: submitLabel,
    toastMessage: toastMessage,
  );
}

/// Stitch Ask Alumni tab (`Alumni network is coming soon` / `You're on the list`)
/// with dotted radial backdrop, 4 floating tilted ambient chips, emblem + WIP
/// pill, wishlist enrollment toggle, and suggestion sheet.
class AskAlumniTab extends StatelessWidget {
  const AskAlumniTab({
    super.key,
    required this.questions,
    required this.onOpenComposer,
    this.scrollController,
    this.isOnWishlist = false,
    this.onJoinWishlist,
    this.topPadding = AppSpacing.md,
    this.bottomPadding = AppSpacing.xl,
  });

  final List<AlumniQuestion> questions;
  final VoidCallback onOpenComposer;
  final ScrollController? scrollController;
  final bool isOnWishlist;
  final VoidCallback? onJoinWishlist;
  final double topPadding;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14.0) / 14.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight =
            constraints.hasBoundedHeight ? constraints.maxHeight : 640.0;
        final unobstructedHeight = maxHeight - topPadding - bottomPadding;

        if (unobstructedHeight >= 580.0 && textScale <= 1.1) {
          final view = ComingSoonView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              topPadding,
              AppSpacing.md,
              bottomPadding,
            ),
            emblemIcon: Icons.school_rounded,
            title: 'Alumni network is coming soon',
            description:
                "We're building a way to connect with alumni for mentorship, referrals and advice.",
            topLeftChip: const ComingSoonChipSpec(
              icon: Icons.handshake_outlined,
              label: '1:1 Mentorship',
            ),
            topRightChip: const ComingSoonChipSpec(
              icon: Icons.work_outline,
              label: 'Referrals',
            ),
            bottomLeftChip: const ComingSoonChipSpec(
              icon: Icons.local_cafe_outlined,
              label: 'Coffee Chats',
            ),
            bottomRightChip: const ComingSoonChipSpec(
              icon: Icons.verified,
              label: 'Verified Alumni',
            ),
            isOnWishlist: isOnWishlist,
            onJoinWishlist: onJoinWishlist,
            wishlistToastMessage: "You're on the alumni wishlist!",
            onOpenSuggestion: onOpenComposer,
          );
          if (scrollController != null) {
            return PrimaryScrollController(
              controller: scrollController!,
              child: view,
            );
          }
          return view;
        }

        return _CompactAskAlumniView(
          scrollController: scrollController,
          topPadding: topPadding,
          bottomPadding: bottomPadding,
          isOnWishlist: isOnWishlist,
          onJoinWishlist: onJoinWishlist,
          onOpenComposer: onOpenComposer,
        );
      },
    );
  }
}

class _CompactAskAlumniView extends StatelessWidget {
  const _CompactAskAlumniView({
    required this.scrollController,
    required this.topPadding,
    required this.bottomPadding,
    required this.isOnWishlist,
    required this.onJoinWishlist,
    required this.onOpenComposer,
  });

  final ScrollController? scrollController;
  final double topPadding;
  final double bottomPadding;
  final bool isOnWishlist;
  final VoidCallback? onJoinWishlist;
  final VoidCallback onOpenComposer;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final successFg = isDark ? AppColors.darkEmerald : AppColors.lightEmerald;
    final wishlistBg = isOnWishlist ? colors.accentGreenTint : colors.primaryAction;
    final wishlistFg = isOnWishlist ? successFg : colors.onPrimaryAction;
    final wishlistBorder =
        isOnWishlist ? Border.all(color: successFg, width: 1) : null;

    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _CompactBackdropPainter(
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
        SingleChildScrollView(
          controller: scrollController,
          primary: scrollController == null ? false : null,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            topPadding,
            AppSpacing.md,
            bottomPadding,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Flexible(
                    child: Transform.rotate(
                      angle: -0.08,
                      child: const _CompactChip(
                        icon: Icons.handshake_outlined,
                        label: '1:1 Mentorship',
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Flexible(
                    child: Transform.rotate(
                      angle: 0.08,
                      child: const _CompactChip(
                        icon: Icons.work_outline,
                        label: 'Referrals',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              const _CompactEmblem(),
              const SizedBox(height: AppSpacing.sm),
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 320),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        'Alumni network is coming soon',
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          color: colors.inkPrimary,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        "We're building a way to connect with alumni for mentorship, referrals and advice.",
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.inkMuted,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Semantics(
                        button: true,
                        toggled: isOnWishlist,
                        label: isOnWishlist
                            ? "You're on the list"
                            : 'Notify me / I want this',
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: AppRadius.fullAll,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              unawaited(HapticFeedback.lightImpact());
                              if (!isOnWishlist) {
                                onJoinWishlist?.call();
                              }
                              showStitchToast(
                                context,
                                "You're on the alumni wishlist!",
                                icon: Icons.check_circle,
                                iconColor: colors.accentGreen,
                              );
                            },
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
                                color: wishlistBg,
                                borderRadius: AppRadius.fullAll,
                                border: wishlistBorder,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Icon(
                                    isOnWishlist
                                        ? Icons.check_circle
                                        : Icons.notifications_active_outlined,
                                    size: 18,
                                    color: wishlistFg,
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
                                        color: wishlistFg,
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
                      const SizedBox(height: AppSpacing.xxs),
                      Semantics(
                        button: true,
                        label: "Suggest what you'd like to see",
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: AppRadius.fullAll,
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: () {
                              unawaited(HapticFeedback.selectionClick());
                              onOpenComposer();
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
                                    "Suggest what you'd like to see",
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
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Flexible(
                      child: Transform.rotate(
                        angle: 0.052,
                        child: const _CompactChip(
                          icon: Icons.local_cafe_outlined,
                          label: 'Coffee Chats',
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Flexible(
                      child: Transform.rotate(
                        angle: -0.052,
                        child: const _CompactChip(
                          icon: Icons.verified,
                          label: 'Verified Alumni',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CompactChip extends StatelessWidget {
  const _CompactChip({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: colors.cardSurface.withValues(alpha: 0.92),
          borderRadius: AppRadius.inputAll,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : colors.border,
            width: 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 13, color: colors.accentBlue),
            const SizedBox(width: 5),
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

class _CompactEmblem extends StatelessWidget {
  const _CompactEmblem();

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        Container(
          width: 72,
          height: 72,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: colors.cardSurface,
            borderRadius: AppRadius.cardLargeAll,
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : colors.border,
              width: 1,
            ),
          ),
          child: ClipRRect(
            borderRadius: AppRadius.inputAll,
            child: DecoratedBox(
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
              child: Center(
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: colors.cardSurface.withValues(alpha: 0.94),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: colors.accentBlue.withValues(alpha: 0.25),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    Icons.school_rounded,
                    size: 22,
                    color: colors.accentBlue,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          bottom: -6,
          right: 2,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(
              color: colors.cardSurface,
              borderRadius: AppRadius.fullAll,
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : colors.border,
                width: 1,
              ),
            ),
            child: Text(
              'WIP',
              style: (textTheme.labelSmall ??
                      const TextStyle(
                        fontSize: 10,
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

class _CompactBackdropPainter extends CustomPainter {
  const _CompactBackdropPainter({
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
  bool shouldRepaint(covariant _CompactBackdropPainter oldDelegate) {
    return dotColor != oldDelegate.dotColor ||
        glowColor != oldDelegate.glowColor;
  }
}
