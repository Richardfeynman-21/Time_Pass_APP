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
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_gender_tag.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../messages/domain/models/messages_models.dart';
import '../../../messages/presentation/providers/messages_provider.dart';
import '../../../messages/presentation/screens/chat_reveal_screen.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../domain/models/connect_models.dart';
import '../providers/connect_provider.dart';
import '../widgets/connect_deck_gate_view.dart';
import 'mutual_match_screen.dart';

enum _RequestsFilter {
  all,
  connect,
  mutualReveals,
}

/// Displays incoming Campus Connect likes and Mutual Identity Reveal requests.
class ConnectRequestsScreen extends ConsumerStatefulWidget {
  const ConnectRequestsScreen({super.key});

  @override
  ConsumerState<ConnectRequestsScreen> createState() =>
      _ConnectRequestsScreenState();
}

class _ConnectRequestsScreenState extends ConsumerState<ConnectRequestsScreen> {
  final Set<String> _busyRequestIds = <String>{};
  final Set<String> _busyRevealChatIds = <String>{};
  _RequestsFilter _activeFilter = _RequestsFilter.all;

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
        if (!ref.read(sessionProvider).isGenderMissing &&
            ref.read(profileProvider).hasConfiguredDeck) {
          await Future.wait<void>(<Future<void>>[
            ref.read(connectProvider.notifier).ensureRequestsLoaded(),
            ref.read(messagesProvider.notifier).ensureLoaded(),
          ]);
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
      showMutualMatchScreen(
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

  void _openRevealChat(BuildContext context, String chatId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.chatRevealPath(chatId)));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRevealScreen(chatId: chatId),
        ),
      ),
    );
  }

  Future<void> _handleAcceptReveal(ChatConversation conversation) async {
    if (_busyRevealChatIds.contains(conversation.id)) return;
    setState(() => _busyRevealChatIds.add(conversation.id));
    unawaited(HapticFeedback.mediumImpact());
    final err = await ref
        .read(messagesProvider.notifier)
        .requestMutualReveal(conversation.id);
    if (!mounted) return;
    setState(() => _busyRevealChatIds.remove(conversation.id));

    if (err != null) {
      showStitchToast(context, err, icon: Icons.error_outline);
      return;
    }
    final updated = ref
        .read(messagesProvider)
        .conversationById(conversation.id);
    final revealedIdentity = updated?.visibleRealIdentity;
    if (revealedIdentity != null) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Identity Revealed'),
          content: Text(
            '${conversation.handle} is $revealedIdentity. You can now view each other\'s real identity in chat.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Done'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _openRevealChat(context, conversation.id);
              },
              child: const Text('Open Chat'),
            ),
          ],
        ),
      );
      return;
    }
    showStitchToast(
      context,
      'Mutual reveal accepted for ${conversation.handle}',
      icon: Icons.verified_user_outlined,
    );
  }

  Future<void> _handleDeclineReveal(ChatConversation conversation) async {
    if (_busyRevealChatIds.contains(conversation.id)) return;
    setState(() => _busyRevealChatIds.add(conversation.id));
    unawaited(HapticFeedback.lightImpact());
    final err = await ref
        .read(messagesProvider.notifier)
        .declineMutualReveal(conversation.id);
    if (!mounted) return;
    setState(() => _busyRevealChatIds.remove(conversation.id));

    if (err != null) {
      showStitchToast(context, err, icon: Icons.error_outline);
      return;
    }
    showStitchToast(
      context,
      'Declined mutual reveal from ${conversation.handle}',
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      profileProvider.select((p) => p.hasConfiguredDeck),
      (previous, next) {
        if (previous != true &&
            next == true &&
            !ref.read(sessionProvider).isGenderMissing) {
          unawaited(ref.read(connectProvider.notifier).ensureRequestsLoaded());
          unawaited(ref.read(messagesProvider.notifier).ensureLoaded());
        }
      },
    );

    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );
    final hasConfiguredDeck = ref.watch(
      profileProvider.select((p) => p.hasConfiguredDeck),
    );
    final state = ref.watch(connectProvider);
    final revealRequests = ref.watch(
      messagesProvider.select((s) => s.incomingRevealRequests),
    );
    final totalPending = state.requestsCount + revealRequests.length;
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
                      'Requests',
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
                  if (!isGenderMissing &&
                      hasConfiguredDeck &&
                      totalPending > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkRose.withValues(alpha: 0.18)
                            : AppColors.lightRose.withValues(alpha: 0.10),
                        borderRadius: AppRadius.fullAll,
                      ),
                      child: Text(
                        '$totalPending pending',
                        style: AppTypography.plusJakarta(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? const Color(0xFFFF5C77)
                              : AppColors.lightRose,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: isGenderMissing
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
                          child: GenderRequiredGateView(
                            featureTitle: 'Connect Requests',
                            actionLabel: 'Back to Campus Feed',
                            onAction: () {
                              final router = GoRouter.maybeOf(context);
                              if (router != null) {
                                router.go(AppRoutes.feed);
                              } else {
                                Navigator.of(context).maybePop();
                              }
                            },
                          ),
                        ),
                      ),
                    )
                  : !hasConfiguredDeck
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
                      onRefresh: () => Future.wait<void>(<Future<void>>[
                        ref.read(connectProvider.notifier).loadRequests(),
                        ref
                            .read(messagesProvider.notifier)
                            .loadInbox(refresh: true, force: true),
                      ]),
                      child: CustomScrollView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: <Widget>[
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                AppSpacing.xs,
                                AppSpacing.md,
                                2,
                              ),
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 440,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: _RequestsFilterChip(
                                          key: const ValueKey<String>(
                                            'requests_filter_all',
                                          ),
                                          label: totalPending > 0
                                              ? 'All ($totalPending)'
                                              : 'All',
                                          selected: _activeFilter ==
                                              _RequestsFilter.all,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _activeFilter =
                                                _RequestsFilter.all,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: _RequestsFilterChip(
                                          key: const ValueKey<String>(
                                            'requests_filter_connect',
                                          ),
                                          label: state.requestsCount > 0
                                              ? 'Connect (${state.requestsCount})'
                                              : 'Connect',
                                          selected: _activeFilter ==
                                              _RequestsFilter.connect,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _activeFilter =
                                                _RequestsFilter.connect,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.xs),
                                      Expanded(
                                        child: _RequestsFilterChip(
                                          key: const ValueKey<String>(
                                            'requests_filter_mutual_reveal',
                                          ),
                                          label: revealRequests.isNotEmpty
                                              ? 'Reveals (${revealRequests.length})'
                                              : 'Reveals',
                                          selected: _activeFilter ==
                                              _RequestsFilter.mutualReveals,
                                          isDark: isDark,
                                          onTap: () => setState(
                                            () => _activeFilter =
                                                _RequestsFilter.mutualReveals,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          if (state.isRequestsLoading &&
                              state.requests.isEmpty &&
                              revealRequests.isEmpty)
                            const SliverToBoxAdapter(
                              child: Padding(
                                padding: EdgeInsets.all(AppSpacing.md),
                                child: TrashlyConnectSkeleton(),
                              ),
                            )
                          else if ((_activeFilter == _RequestsFilter.all &&
                                  state.requests.isEmpty &&
                                  revealRequests.isEmpty) ||
                              (_activeFilter == _RequestsFilter.connect &&
                                  state.requests.isEmpty) ||
                              (_activeFilter == _RequestsFilter.mutualReveals &&
                                  revealRequests.isEmpty))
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
                                      title: _activeFilter ==
                                              _RequestsFilter.mutualReveals
                                          ? 'No mutual reveal requests'
                                          : 'No pending requests yet',
                                      description: _activeFilter ==
                                              _RequestsFilter.mutualReveals
                                          ? 'When a match requests to reveal real identities with you, it will appear here to accept or decline.'
                                          : 'Incoming Match Deck likes and mutual identity reveal requests will appear here for you to accept or decline.',
                                      onBackToDeck: () => _handleBack(context),
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else ...<Widget>[
                            if (_activeFilter !=
                                    _RequestsFilter.mutualReveals &&
                                state.requests.isNotEmpty) ...<Widget>[
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.xs,
                                    AppSpacing.md,
                                    2,
                                  ),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 440,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Connect Requests',
                                            style: AppTypography.plusJakarta(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.4,
                                              color: inkColor,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Students who liked your Match Deck appear here. Accept to spark a private chat.',
                                            style: AppTypography.plusJakarta(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w400,
                                              color: mutedColor,
                                            ),
                                          ),
                                        ],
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
                                  AppSpacing.sm,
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
                                            bottom: 12,
                                          ),
                                          child: _RequestProfileCard(
                                            request: request,
                                            isDark: isDark,
                                            isBusy: isBusy,
                                            onAccept: () => unawaited(
                                              _handleAccept(request),
                                            ),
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
                            if (_activeFilter != _RequestsFilter.connect &&
                                revealRequests.isNotEmpty) ...<Widget>[
                              SliverToBoxAdapter(
                                child: Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    AppSpacing.md,
                                    AppSpacing.xs,
                                    AppSpacing.md,
                                    2,
                                  ),
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 440,
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            'Mutual Reveal Requests',
                                            style: AppTypography.plusJakarta(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                              letterSpacing: 0.4,
                                              color: inkColor,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Accepting shares both real campus names and branches simultaneously — never one-way.',
                                            style: AppTypography.plusJakarta(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w400,
                                              color: mutedColor,
                                            ),
                                          ),
                                        ],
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
                                  itemCount: revealRequests.length,
                                  itemBuilder: (context, index) {
                                    final conversation = revealRequests[index];
                                    final isBusy = _busyRevealChatIds
                                        .contains(conversation.id);
                                    return Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 440,
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: AppSpacing.md,
                                          ),
                                          child: _MutualRevealRequestCard(
                                            conversation: conversation,
                                            isDark: isDark,
                                            isBusy: isBusy,
                                            onOpenChat: () => _openRevealChat(
                                              context,
                                              conversation.id,
                                            ),
                                            onAccept: () => unawaited(
                                              _handleAcceptReveal(conversation),
                                            ),
                                            onDecline: () => unawaited(
                                              _handleDeclineReveal(
                                                conversation,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                            const SliverToBoxAdapter(
                              child: SizedBox(height: AppSpacing.xl),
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
      padding: const EdgeInsets.all(AppSpacing.md),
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
                    Row(
                      children: <Widget>[
                        Flexible(
                          child: Text(
                            profile.handle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.plusJakarta(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: inkPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        TrashlyGenderTag(
                          label: profile.genderLabel,
                          symbol: profile.genderSymbol,
                          compact: true,
                        ),
                      ],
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
            const SizedBox(height: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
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
          const SizedBox(height: AppSpacing.sm),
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

class _RequestsFilterChip extends StatelessWidget {
  const _RequestsFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.isDark,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected
        ? (isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose)
        : (isDark ? const Color(0xFF1A1A20) : const Color(0xFFF3F4F6));
    final border = selected
        ? Colors.transparent
        : (isDark
            ? Colors.white.withValues(alpha: 0.08)
            : const Color(0xFFE5E7EB));
    final fg = selected
        ? Colors.white
        : (isDark ? AppColors.darkInkSecondary : AppColors.lightConnectInk);

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(color: border, width: 1),
        ),
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Center(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.plusJakarta(
                    fontSize: 12.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    color: fg,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MutualRevealRequestCard extends StatelessWidget {
  const _MutualRevealRequestCard({
    required this.conversation,
    required this.isDark,
    required this.isBusy,
    required this.onOpenChat,
    required this.onAccept,
    required this.onDecline,
  });

  final ChatConversation conversation;
  final bool isDark;
  final bool isBusy;
  final VoidCallback onOpenChat;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? const Color(0xFF16161B) : AppColors.lightSurface;
    final cardBorder = isDark
        ? Colors.white.withValues(alpha: 0.09)
        : const Color(0xFFE7E5E4);
    final inkPrimary =
        isDark ? AppColors.darkInkPrimary : AppColors.lightConnectInk;
    final inkMuted =
        isDark ? AppColors.darkInkSecondary : const Color(0xFF78716C);
    final accent = isDark ? const Color(0xFFFF5C77) : AppColors.lightRose;
    final pillBg = isDark
        ? AppColors.darkRose.withValues(alpha: 0.16)
        : AppColors.lightRose.withValues(alpha: 0.10);
    final onlineColor = isDark ? AppColors.darkEmerald : AppColors.lightGreen;
    final lastPreview = conversation.lastMessage?.text ?? 'Open chat to view conversation';

    return Container(
      key: ValueKey<String>('mutual_reveal_card_${conversation.id}'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            onTap: onOpenChat,
            borderRadius: AppRadius.inputAll,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 48,
                    height: 48,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        TrashlyAvatar(
                          imageUrl: conversation.imageUrl,
                          initials: conversation.initials,
                          emoji: conversation.emoji,
                          size: 48,
                          backgroundColor: isDark
                              ? const Color(0xFF222228)
                              : const Color(0xFFEFF2F7),
                          borderColor: cardBorder,
                          semanticLabel: '${conversation.handle} avatar',
                        ),
                        if (conversation.isOnline)
                          Positioned(
                            right: -1,
                            bottom: -1,
                            child: TrashlyPulseDot(
                              color: onlineColor,
                              size: 12,
                              ringBorderColor: cardBg,
                              ringBorderWidth: 2,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                conversation.handle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.plusJakarta(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: inkPrimary,
                                ),
                              ),
                            ),
                            if (conversation.hasGenderLabel) ...<Widget>[
                              const SizedBox(width: 6),
                              TrashlyGenderTag(
                                label: conversation.genderLabel,
                                symbol: conversation.genderSymbol,
                                compact: true,
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          conversation.timeAgo,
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
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: inkMuted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: pillBg,
              borderRadius: AppRadius.inputAll,
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.key_outlined, size: 16, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Requested a mutual identity reveal',
                    style: AppTypography.plusJakarta(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            lastPreview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.plusJakarta(
              fontSize: 13,
              color: inkMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: <Widget>[
              Expanded(
                child: TrashlyButton(
                  key: ValueKey<String>(
                    'mutual_reveal_decline_${conversation.id}',
                  ),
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
                  key: ValueKey<String>(
                    'mutual_reveal_accept_${conversation.id}',
                  ),
                  label: 'Accept & Reveal',
                  leadingIcon: Icons.verified_user_outlined,
                  isLoading: isBusy,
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
    required this.title,
    required this.description,
    required this.onBackToDeck,
  });

  final bool isDark;
  final String title;
  final String description;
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
            title,
            textAlign: TextAlign.center,
            style: AppTypography.plusJakarta(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: inkPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            description,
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
