import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../domain/models/connect_models.dart';
import '../providers/connect_provider.dart';
import '../widgets/connect_deck_gate_view.dart';
import '../widgets/connect_sheets.dart';

/// Displays incoming Campus Connect requests from students who liked the user's profile.
class ConnectRequestsScreen extends ConsumerStatefulWidget {
  const ConnectRequestsScreen({super.key});

  @override
  ConsumerState<ConnectRequestsScreen> createState() =>
      _ConnectRequestsScreenState();
}

class _ConnectRequestsScreenState extends ConsumerState<ConnectRequestsScreen> {
  final Set<String> _busyRequestIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(() async {
        if (ref.read(sessionProvider).status == SessionStatus.unknown) {
          await ref.read(profileProvider.notifier).refreshProfile();
          if (!mounted) return;
        }
        if (ref.read(profileProvider).hasConfiguredDeck) {
          await ref.read(connectProvider.notifier).loadRequests();
        }
      }());
    });
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.connect);
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  void _openChat(BuildContext context, String? chatId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (chatId != null && chatId.isNotEmpty) {
        unawaited(router.push(AppRoutes.chatRevealPath(chatId)));
      } else {
        router.go(AppRoutes.messages);
      }
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _handleAccept(ConnectRequestItem request) async {
    if (_busyRequestIds.contains(request.id)) return;
    setState(() => _busyRequestIds.add(request.id));
    unawaited(HapticFeedback.mediumImpact());
    final result =
        await ref.read(connectProvider.notifier).acceptRequest(request.id);
    if (!mounted) return;
    setState(() => _busyRequestIds.remove(request.id));

    final profile = result.profile;
    if (profile == null) {
      showStitchToast(
        context,
        'Could not accept request. Please try again.',
        icon: Icons.error_outline,
      );
      return;
    }

    unawaited(
      showMutualMatchSheet(
        context,
        profile: profile,
        onMessagePressed: () => _openChat(context, result.conversation?.id),
      ),
    );
  }

  Future<void> _handleDecline(ConnectRequestItem request) async {
    if (_busyRequestIds.contains(request.id)) return;
    setState(() => _busyRequestIds.add(request.id));
    unawaited(HapticFeedback.lightImpact());
    final declined =
        await ref.read(connectProvider.notifier).declineRequest(request.id);
    if (!mounted) return;
    setState(() => _busyRequestIds.remove(request.id));

    if (declined == null) {
      showStitchToast(
        context,
        'Could not decline request. Please try again.',
        icon: Icons.error_outline,
      );
      return;
    }
    showStitchToast(context, 'Declined request from ${declined.handle}');
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      profileProvider.select((p) => p.hasConfiguredDeck),
      (previous, next) {
        if (previous != true && next == true) {
          unawaited(ref.read(connectProvider.notifier).loadRequests());
        }
      },
    );

    final hasConfiguredDeck = ref.watch(
      profileProvider.select((p) => p.hasConfiguredDeck),
    );
    final state = ref.watch(connectProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor =
        isDark ? AppColors.darkCanvas : AppColors.lightConnectCanvas;
    final borderColor =
        isDark ? AppColors.darkBorder : const Color(0x99E7E5E4);
    final inkColor =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final mutedColor =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF78716C);

    return Scaffold(
      backgroundColor: canvasColor,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              decoration: BoxDecoration(
                color: canvasColor.withValues(alpha: 0.94),
                border: Border(
                  bottom: BorderSide(color: borderColor, width: 1),
                ),
              ),
              child: Row(
                children: <Widget>[
                  TrashlyIconButton(
                    key: const ValueKey<String>('connect_requests_back_button'),
                    icon: Icons.arrow_back_ios_new,
                    semanticLabel: 'Back to Connect',
                    iconSize: 20,
                    iconColor: inkColor,
                    onPressed: () => _handleBack(context),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: Text(
                      'Connect Requests',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.plusJakarta(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: inkColor,
                      ),
                    ),
                  ),
                  if (hasConfiguredDeck && state.requestsCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkRedTint
                            : AppColors.lightBlueSoft,
                        borderRadius: AppRadius.fullAll,
                      ),
                      child: Text(
                        '${state.requestsCount} pending',
                        style: AppTypography.plusJakarta(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkPrimaryAccent
                              : AppColors.lightBlueAccent,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: !hasConfiguredDeck
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                        AppSpacing.xxl,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: const ConnectDeckGateView(
                            featureTitle: 'Connect Requests',
                            description:
                                'Create your Match Deck with a prompt and vibe chips before viewing incoming likes or other campus profiles.',
                          ),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () =>
                          ref.read(connectProvider.notifier).loadRequests(),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: <Widget>[
                          if (state.isRequestsLoading && state.requests.isEmpty)
                            const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(AppSpacing.md),
                                child: TrashlyConnectSkeleton(),
                              ),
                            )
                          else if (state.requests.isEmpty)
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.xl,
                                  AppSpacing.md,
                                  AppSpacing.xxl,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 400,
                                    ),
                                    child: _EmptyRequestsCard(
                                      isDark: isDark,
                                      onBackToDeck: () => _handleBack(context),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else ...<Widget>[
                            SliverToBoxAdapter(
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  AppSpacing.md,
                                  AppSpacing.md,
                                  AppSpacing.md,
                                  AppSpacing.xs,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 440,
                                    ),
                                    child: Text(
                                      'Students who liked your Match Deck appear here. Accept to spark a private chat.',
                                      style: AppTypography.plusJakarta(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w400,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.xs,
                                AppSpacing.md,
                                AppSpacing.xxl,
                              ),
                              sliver: SliverList.builder(
                                itemCount: state.requests.length,
                                itemBuilder: (context, index) {
                                  final request = state.requests[index];
                                  final isBusy =
                                      _busyRequestIds.contains(request.id);
                                  return Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 440,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: AppSpacing.md,
                                        ),
                                        child: _RequestProfileCard(
                                          request: request,
                                          isDark: isDark,
                                          isBusy: isBusy,
                                          onAccept: () =>
                                              unawaited(_handleAccept(request)),
                                          onDecline: () => unawaited(
                                            _handleDecline(request),
                                          ),
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RequestProfileCard extends StatelessWidget {
  const _RequestProfileCard({
    required this.request,
    required this.isDark,
    required this.isBusy,
    required this.onAccept,
    required this.onDecline,
  });

  final ConnectRequestItem request;
  final bool isDark;
  final bool isBusy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final profile = request.profile;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder =
        isDark ? AppColors.darkBorder : const Color(0xFFE7E5E4);
    final inkPrimary =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final inkMuted =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF78716C);
    final subtleBg =
        isDark ? AppColors.darkSurfaceRecessed : const Color(0xFFF5F5F4);

    return Container(
      key: ValueKey<String>('connect_request_card_${request.id}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: subtleBg,
                  borderRadius: AppRadius.inputAll,
                  border: Border.all(color: cardBorder),
                ),
                alignment: Alignment.center,
                child: Text(
                  profile.emoji,
                  style: const TextStyle(fontSize: 24),
                ),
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
                        color: inkPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${profile.verificationLabel} · ${request.requestedAtLabel}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.plusJakarta(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (profile.prompts.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: subtleBg,
                borderRadius: AppRadius.inputAll,
                border: Border.all(color: cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    profile.prompts.first.label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.plusJakarta(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.7,
                      color: isDark
                          ? AppColors.darkPrimaryAccent
                          : AppColors.lightBlueAccent,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    profile.prompts.first.answer,
                    style: AppTypography.playfairQuote(
                      fontSize: 16,
                      color: inkPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (profile.vibeTags.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: profile.vibeTags
                  .map(
                    (tag) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: subtleBg,
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(color: cardBorder),
                      ),
                      child: Text(
                        tag,
                        style: AppTypography.plusJakarta(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: inkPrimary,
                        ),
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          Row(
            children: <Widget>[
              Expanded(
                child: TrashlyButton(
                  key: ValueKey<String>('connect_request_decline_${request.id}'),
                  label: 'Decline',
                  leadingIcon: Icons.close,
                  variant: TrashlyButtonVariant.subtle,
                  isExpanded: true,
                  onPressed: isBusy ? null : onDecline,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: TrashlyButton(
                  key: ValueKey<String>('connect_request_accept_${request.id}'),
                  label: 'Accept',
                  leadingIcon: Icons.favorite,
                  isExpanded: true,
                  onPressed: isBusy ? null : onAccept,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyRequestsCard extends StatelessWidget {
  const _EmptyRequestsCard({
    required this.isDark,
    required this.onBackToDeck,
  });

  final bool isDark;
  final VoidCallback onBackToDeck;

  @override
  Widget build(BuildContext context) {
    final accentColor =
        isDark ? AppColors.darkPrimaryAccent : AppColors.lightBlueAccent;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final cardBorder = isDark ? AppColors.darkBorder : const Color(0xFFF5F5F4);
    final inkPrimary =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final inkMuted =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF78716C);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Center(
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceRecessed
                    : AppColors.lightBlueSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.inbox_outlined, size: 26, color: accentColor),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'No pending requests yet',
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: inkPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'When someone likes your Match Deck, their request will appear here for you to accept or decline.',
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 14,
              height: 1.45,
              color: inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          TrashlyButton(
            label: 'Back to Deck',
            isExpanded: true,
            onPressed: onBackToDeck,
          ),
        ],
      ),
    );
  }
}
