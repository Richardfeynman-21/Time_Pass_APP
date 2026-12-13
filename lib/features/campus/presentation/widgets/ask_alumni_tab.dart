import 'dart:async' show FutureOr;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/coming_soon_view.dart';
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
    this.isOnWishlist = false,
    this.onJoinWishlist,
    this.bottomPadding = AppSpacing.xl,
  });

  final List<AlumniQuestion> questions;
  final VoidCallback onOpenComposer;
  final bool isOnWishlist;
  final VoidCallback? onJoinWishlist;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    return ComingSoonView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.lg,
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
  }
}
