import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../connect/presentation/providers/connect_provider.dart';
import '../../../connect/presentation/screens/connect_requests_screen.dart';
import '../../../connect/presentation/widgets/connect_deck_gate_view.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../domain/models/messages_models.dart';
import '../providers/messages_provider.dart';
import '../widgets/conversation_tile.dart';
import 'chat_reveal_screen.dart';

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

/// Connected 1-on-1 conversations inbox (4th shell tab `Connect`), strictly
/// replicating Stitch `10`/`23` (Light) and `53`/`54` (Dark).
class MessagesScreen extends ConsumerStatefulWidget {
  const MessagesScreen({
    super.key,
    this.embeddedInShell = false,
    this.onOpenMatchDeck,
    this.onOpenChat,
  });

  final bool embeddedInShell;
  final VoidCallback? onOpenMatchDeck;
  final ValueChanged<String>? onOpenChat;

  @override
  ConsumerState<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends ConsumerState<MessagesScreen>
    with WidgetsBindingObserver {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _searchController.addListener(_onSearchChanged);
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
            ref.read(messagesProvider.notifier).ensureLoaded(),
            ref.read(connectProvider.notifier).ensureRequestsLoaded(),
          ]);
        }
      }());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        mounted &&
        ref.read(sessionProvider).activeChatId == null &&
        !ref.read(sessionProvider).isGenderMissing &&
        ref.read(profileProvider).hasConfiguredDeck) {
      unawaited(ref.read(messagesProvider.notifier).refreshIfStale());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim().toLowerCase();
    if (next != _searchQuery) {
      setState(() => _searchQuery = next);
    }
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.feed);
      }
      return;
    }
    unawaited(Navigator.of(context).maybePop());
  }

  void _handleOpenMatchDeck(BuildContext context) {
    if (widget.onOpenMatchDeck != null) {
      widget.onOpenMatchDeck!();
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.connect));
      return;
    }
    showStitchToast(context, 'Match Deck opens from the app router.');
  }

  void _handleOpenRequests(BuildContext context) {
    unawaited(HapticFeedback.selectionClick());
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.connectRequests));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => const ConnectRequestsScreen(),
        ),
      ),
    );
  }

  void _handleOpenChat(
    BuildContext context,
    ChatConversation conversation,
  ) {
    ref.read(messagesProvider.notifier).clearLocalUnread(conversation.id);
    if (widget.onOpenChat != null) {
      widget.onOpenChat!(conversation.id);
      return;
    }
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      unawaited(router.push(AppRoutes.chatRevealPath(conversation.id)));
      return;
    }
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChatRevealScreen(chatId: conversation.id),
        ),
      ),
    );
  }

  List<ChatConversation> _applySearchFilter(
    List<ChatConversation> conversations,
  ) {
    if (_searchQuery.isEmpty) return conversations;
    return conversations.where((c) {
      final handleMatch = c.handle.toLowerCase().contains(_searchQuery);
      final identityMatch = (c.visibleRealIdentity ?? '')
          .toLowerCase()
          .contains(_searchQuery);
      final previewMatch =
          (c.lastMessage?.text ?? '').toLowerCase().contains(_searchQuery);
      return handleMatch || identityMatch || previewMatch;
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      profileProvider.select((p) => p.hasConfiguredDeck),
      (previous, next) {
        if (previous != true &&
            next == true &&
            !ref.read(sessionProvider).isGenderMissing) {
          unawaited(ref.read(messagesProvider.notifier).ensureLoaded());
          unawaited(ref.read(connectProvider.notifier).ensureRequestsLoaded());
        }
      },
    );

    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );
    final hasConfiguredDeck = ref.watch(
      profileProvider.select((p) => p.hasConfiguredDeck),
    );
    final state = ref.watch(messagesProvider);
    final connectRequestsCount = ref.watch(
      connectProvider.select((s) => s.requestsCount),
    );
    final totalRequestsCount =
        connectRequestsCount + state.incomingRevealRequestsCount;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;

    final allConversations = state.conversations;
    final filtered = _applySearchFilter(allConversations);
    final isCompletelyEmpty = allConversations.isEmpty;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final hasFloatingNav =
        widget.embeddedInShell && MediaQuery.sizeOf(context).width < 600.0;
    final bottomListPadding =
        (hasFloatingNav ? 112.0 : AppSpacing.xl) + bottomInset;

    final Widget body = TrashlyAutoHideChromeHost(
      child: ColoredBox(
        color: canvasColor,
        child: Column(
          children: <Widget>[
            // Sticky Frosted Instagram DM Header (auto-hides smoothly on vertical scroll)
            ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: canvasColor.withValues(alpha: 0.86),
                    border: Border(
                      bottom: BorderSide(
                        color: borderColor.withValues(alpha: isDark ? 1.0 : 0.7),
                        width: 0.5,
                      ),
                    ),
                  ),
                  child: SafeArea(
                bottom: false,
                child: TrashlyAutoHideHeader(
                  child: SizedBox(
                    height: 56,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                      child: Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          if (!widget.embeddedInShell)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TrashlyIconButton(
                                key: const ValueKey<String>('messages_back_button'),
                                icon: Icons.arrow_back_ios_new,
                                semanticLabel: 'Go back',
                                iconSize: 20,
                                iconColor: inkColor,
                                onPressed: () => _handleBack(context),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 52),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                const TrashlyLogoMark(size: 32),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Messages',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.3,
                                      color: inkColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Align(
                            alignment: Alignment.centerRight,
                            child: StitchProfileHeaderButton(),
                          ),
                    ],
                  ),
                ),
                ),
              ),
            ),
              ),
            ),
          ),
          // Scrollable Main Feed (gated behind gender & deck creation)
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: isGenderMissing
                  ? SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                        bottomListPadding,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: GenderRequiredGateView(
                            featureTitle: 'Match Deck & Messages',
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
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.lg,
                        AppSpacing.md,
                        bottomListPadding,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 400),
                          child: const ConnectDeckGateView(
                            featureTitle: 'Messages & Sparks',
                            description:
                                'Create your Match Deck with a lead prompt and vibe chips before viewing other profiles, sparks, or messages.',
                            icon: Icons.chat_bubble_outline,
                          ),
                        ),
                      ),
                    )
                  : RefreshIndicator(
                onRefresh: () => Future.wait<void>(<Future<void>>[
                  ref
                      .read(messagesProvider.notifier)
                      .loadInbox(refresh: true, force: true),
                  ref.read(connectProvider.notifier).loadRequests(),
                ]),
                child: CustomScrollView(
                scrollCacheExtent: const ScrollCacheExtent.pixels(600),
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: <Widget>[
                // Search Bar + Glowing Sparks Match Deck Card
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    0,
                  ),
                  sliver: SliverList.list(
                    children: <Widget>[
                      _SearchMessagesField(
                        controller: _searchController,
                        isDark: isDark,
                        hasText: _searchQuery.isNotEmpty,
                        onClear: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      ),
                      const SizedBox(height: AppSpacing.md),
                      _SparksMatchDeckCard(
                        isDark: isDark,
                        activeUsersNow: state.activeUsersNow,
                        onTap: () => _handleOpenMatchDeck(context),
                      ),
                    ],
                  ),
                ),
                if ((!state.hasInitialized || state.isLoading) &&
                    isCompletelyEmpty)
                  const SliverToBoxAdapter(
                    child: TrashlyMessagesSkeleton(),
                  )
                else if (isCompletelyEmpty)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.xl,
                        AppSpacing.md,
                        bottomListPadding,
                      ),
                      child: _MessagesEmptyState(
                        isDark: isDark,
                        onFindSparks: () => _handleOpenMatchDeck(context),
                      ),
                    ),
                  )
                else ...<Widget>[
                  // Chats + Instagram-style Requests Bar
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.sm,
                        AppSpacing.sm,
                        AppSpacing.xs,
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'CHATS',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.8,
                              color: inkColor,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Flexible(
                            child: _RequestsLinkButton(
                              isDark: isDark,
                              totalRequestsCount: totalRequestsCount,
                              onTap: () => _handleOpenRequests(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (filtered.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.sm,
                          AppSpacing.md,
                          bottomListPadding,
                        ),
                        child: Container(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkCardSurface
                                : AppColors.lightSurface,
                            borderRadius: AppRadius.inputAll,
                            border: Border.all(color: borderColor, width: 1),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'No matching conversations',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: inkColor,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                'Try another handle or keyword.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: mutedColor,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.md),
                              TrashlyButton(
                                label: 'Clear search',
                                variant: TrashlyButtonVariant.subtle,
                                size: TrashlyButtonSize.compact,
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.only(bottom: bottomListPadding),
                      sliver: SliverList.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final conversation = filtered[index];
                          return ConversationTile(
                            key: ValueKey<String>(conversation.id),
                            conversation: conversation,
                            onTap: () =>
                                _handleOpenChat(context, conversation),
                            onMarkAsRead: () {
                              if (conversation.unreadCount <= 0) {
                                return;
                              }
                              unawaited(
                                ref
                                    .read(messagesProvider.notifier)
                                    .markConversationRead(conversation.id),
                              );
                              showStitchToast(
                                context,
                                'Marked as read',
                              );
                            },
                          );
                        },
                      ),
                    ),
                ],
              ],
            ),
            ),
            ),
          ),
        ],
        ),
      ),
    );

    if (widget.embeddedInShell) {
      return body;
    }

    return Scaffold(
      backgroundColor: canvasColor,
      resizeToAvoidBottomInset: true,
      body: body,
    );
  }
}

class _SearchMessagesField extends StatelessWidget {
  const _SearchMessagesField({
    required this.controller,
    required this.isDark,
    required this.hasText,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool isDark;
  final bool hasText;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF262626) : const Color(0xFFEFEFEF);
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : const Color(0xFF6B7280);

    return Container(
      constraints: const BoxConstraints(
        minHeight: 42,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Icon(Icons.search, size: 18, color: mutedColor),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: TextField(
              controller: controller,
              style: TextStyle(fontSize: 14, height: 1.25, color: inkColor),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                constraints: const BoxConstraints(),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: 'Search messages',
                hintStyle: TextStyle(
                  fontSize: 14,
                  height: 1.25,
                  color: mutedColor,
                ),
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
            ),
          ),
          if (hasText)
            TrashlyIconButton(
              icon: Icons.close,
              semanticLabel: 'Clear search',
              iconSize: 18,
              visualSize: 32,
              iconColor: mutedColor,
              onPressed: onClear,
            ),
        ],
      ),
    );
  }
}

class _SparksMatchDeckCard extends StatefulWidget {
  const _SparksMatchDeckCard({
    required this.isDark,
    required this.activeUsersNow,
    required this.onTap,
  });

  final bool isDark;
  final int activeUsersNow;
  final VoidCallback onTap;

  @override
  State<_SparksMatchDeckCard> createState() => _SparksMatchDeckCardState();
}

class _SparksMatchDeckCardState extends State<_SparksMatchDeckCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _glowController;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _glowController = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 2600),
      )..repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _glowController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final exploreBg =
        widget.isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    final exploreFg =
        widget.isDark ? const Color(0xFFFF5C77) : AppColors.lightRose;

    Widget buildCard(double glowT) {
      final activeCopy =
          '${widget.activeUsersNow} ${widget.activeUsersNow == 1 ? 'person' : 'people'} active on campus now';
      return Semantics(
        button: true,
        label: 'Sparks Match Deck, $activeCopy, Explore',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              unawaited(HapticFeedback.selectionClick());
              widget.onTap();
            },
            borderRadius: AppRadius.inputAll,
            child: Ink(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    Color(0xFFFF3B5C),
                    Color(0xFFE11D48),
                    Color(0xFF9F1239),
                  ],
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFFE11D48).withValues(
                      alpha: 0.28 + glowT * 0.14,
                    ),
                    blurRadius: 18 + glowT * 6,
                    spreadRadius: -2,
                    offset: Offset(0, 6 + glowT * 2),
                  ),
                ],
              ),
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: widget.isDark
                          ? AppColors.darkCardSurface.withValues(alpha: 0.25)
                          : Colors.white.withValues(alpha: 0.20),
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.auto_awesome,
                      size: 24,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'Sparks Match Deck',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          activeCopy,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: exploreBg,
                      borderRadius: AppRadius.fullAll,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'Explore',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: exploreFg,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward,
                          size: 14,
                          color: exploreFg,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_glowController == null) {
      return buildCard(0.0);
    }
    return AnimatedBuilder(
      animation: _glowController!,
      builder: (_, _) => buildCard(_glowController!.value),
    );
  }
}

class _RequestsLinkButton extends StatelessWidget {
  const _RequestsLinkButton({
    required this.isDark,
    required this.totalRequestsCount,
    required this.onTap,
  });

  final bool isDark;
  final int totalRequestsCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = isDark ? const Color(0xFFFF5C77) : AppColors.lightRose;
    final pillBg = isDark
        ? AppColors.darkRose.withValues(alpha: 0.16)
        : AppColors.lightRose.withValues(alpha: 0.10);

    return Semantics(
      button: true,
      label: totalRequestsCount > 0
          ? 'Requests, $totalRequestsCount pending'
          : 'Requests',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          key: const ValueKey<String>('messages_requests_button'),
          onTap: onTap,
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'Requests',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: accent,
                      ),
                    ),
                  ),
                  if (totalRequestsCount > 0) ...<Widget>[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: pillBg,
                        borderRadius: AppRadius.fullAll,
                      ),
                      child: Text(
                        '$totalRequestsCount',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: accent,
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

class _MessagesEmptyState extends StatelessWidget {
  const _MessagesEmptyState({
    required this.isDark,
    required this.onFindSparks,
  });

  final bool isDark;
  final VoidCallback onFindSparks;

  @override
  Widget build(BuildContext context) {
    final cardBg = isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final ctaBg = isDark ? AppColors.darkRose : AppColors.lightRose;

    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Container(
            width: 150,
            height: 150,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: AppRadius.cardXlAll,
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? <Color>[
                              AppColors.darkRose.withValues(alpha: 0.25),
                              AppColors.sparksGradientEnd
                                  .withValues(alpha: 0.25),
                            ]
                          : <Color>[
                              AppColors.lightBlueSoft,
                              AppColors.lightRedTint,
                            ],
                    ),
                    shape: BoxShape.circle,
                  ),
                ),
                Icon(
                  Icons.auto_awesome,
                  size: 46,
                  color: isDark
                      ? const Color(0xFFFB7185)
                      : AppColors.lightBlueAccent,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'No messages yet',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w600,
              color: inkColor,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 260),
            child: Text(
              'Swipe through the campus deck to spark a match and start your first conversation.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: mutedColor,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Semantics(
            button: true,
            label: 'Find your Sparks',
            child: Material(
              color: ctaBg,
              borderRadius: AppRadius.fullAll,
              child: InkWell(
                onTap: () {
                  unawaited(HapticFeedback.selectionClick());
                  onFindSparks();
                },
                borderRadius: AppRadius.fullAll,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSpacing.minTouchTarget,
                  ),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: 12,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.auto_awesome,
                          size: 19,
                          color: Colors.white,
                        ),
                        SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            'Find your Sparks',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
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
        ],
      ),
    );
  }
}
