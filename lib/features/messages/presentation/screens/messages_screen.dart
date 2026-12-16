import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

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
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_chrome_visibility.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_logo.dart';
import '../../../../core/widgets/trashly_shell_scaffold.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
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

class _MessagesScreenState extends ConsumerState<MessagesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(() async {
        if (ref.read(sessionProvider).status == SessionStatus.unknown) {
          await ref.read(profileProvider.notifier).refreshProfile();
          if (!mounted) return;
        }
        if (ref.read(profileProvider).hasConfiguredDeck) {
          await ref.read(messagesProvider.notifier).ensureLoaded();
        }
      }());
    });
  }

  @override
  void dispose() {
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

  void _handleOpenChat(
    BuildContext context,
    ChatConversation conversation,
  ) {
    unawaited(
      ref.read(messagesProvider.notifier).markConversationRead(conversation.id),
    );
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
        if (previous != true && next == true) {
          unawaited(ref.read(messagesProvider.notifier).loadInbox(refresh: true));
        }
      },
    );

    final hasConfiguredDeck = ref.watch(
      profileProvider.select((p) => p.hasConfiguredDeck),
    );
    final state = ref.watch(messagesProvider);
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
            // Sticky Stitch Header (auto-hides smoothly on vertical scroll)
            Container(
              decoration: BoxDecoration(
                color: isDark ? canvasColor.withValues(alpha: 0.95) : null,
                gradient: isDark
                    ? null
                    : const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: <Color>[
                          AppColors.lightRedTint,
                          AppColors.lightSurface,
                        ],
                      ),
                border: Border(
                  bottom: BorderSide(
                    color: isDark
                        ? borderColor
                        : AppColors.lightRose.withValues(alpha: 0.16),
                    width: 1,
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
          // Scrollable Main Feed (gated behind deck creation)
          Expanded(
            child: SafeArea(
              top: false,
              bottom: false,
              child: !hasConfiguredDeck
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
                onRefresh: () =>
                    ref.read(messagesProvider.notifier).loadInbox(refresh: true),
                child: CustomScrollView(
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
                  // Horizontal New Sparks Row
                  if (state.sparks.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.md),
                        child: _NewSparksSection(
                          isDark: isDark,
                          sparks: state.sparks,
                          onTapSpark: (spark) {
                            if (spark.conversationId != null) {
                              final match = state.conversationById(
                                spark.conversationId!,
                              );
                              if (match != null) {
                                _handleOpenChat(context, match);
                                return;
                              }
                            }
                            _handleOpenMatchDeck(context);
                          },
                        ),
                      ),
                    ),
                  // Chats Section Header
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.md,
                        AppSpacing.sm,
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
                            child: Text(
                              'Swipe row for options',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w400,
                                color: mutedColor,
                              ),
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
                      padding: EdgeInsets.fromLTRB(
                        AppSpacing.md,
                        0,
                        AppSpacing.md,
                        bottomListPadding,
                      ),
                      sliver: SliverList.builder(
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final conversation = filtered[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: ConversationTile(
                              key: ValueKey<String>(conversation.id),
                              conversation: conversation,
                              onTap: () =>
                                  _handleOpenChat(context, conversation),
                              onToggleMute: () {
                                final wasMuted = conversation.isMuted;
                                unawaited(
                                  ref
                                      .read(messagesProvider.notifier)
                                      .toggleMute(conversation.id),
                                );
                                showStitchToast(
                                  context,
                                  wasMuted
                                      ? 'Notifications unmuted'
                                      : 'Conversation muted',
                                );
                              },
                              onDelete: () {
                                unawaited(
                                  ref
                                      .read(messagesProvider.notifier)
                                      .leaveConversation(conversation.id),
                                );
                                showStitchToast(
                                  context,
                                  'Conversation deleted',
                                );
                              },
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
    final bg = isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.lightSurfaceSubtle;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;

    return Container(
      constraints: const BoxConstraints(
        minHeight: AppSpacing.minTouchTarget,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: borderColor, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
      child: Row(
        children: <Widget>[
          Icon(Icons.search, size: 19, color: mutedColor),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: TextField(
              controller: controller,
              style: TextStyle(fontSize: 14, color: inkColor),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                isDense: true,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                hintText: 'Search messages',
                hintStyle: TextStyle(fontSize: 14, color: mutedColor),
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
        widget.isDark ? const Color(0xFFFB7185) : AppColors.lightBlueAccent;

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
                    AppColors.sparksGradientStart,
                    AppColors.sparksGradientMid,
                    AppColors.sparksGradientEnd,
                  ],
                ),
                borderRadius: AppRadius.inputAll,
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.sparksGradientEnd.withValues(
                      alpha: 0.35 + glowT * 0.15,
                    ),
                    blurRadius: 20 + glowT * 6,
                    spreadRadius: -2,
                    offset: Offset(0, 8 + glowT * 2),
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

class _NewSparksSection extends StatelessWidget {
  const _NewSparksSection({
    required this.isDark,
    required this.sparks,
    required this.onTapSpark,
  });

  final bool isDark;
  final List<SparkItem> sparks;
  final ValueChanged<SparkItem> onTapSpark;

  @override
  Widget build(BuildContext context) {
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final badgeBg = isDark
        ? AppColors.darkRose.withValues(alpha: 0.16)
        : AppColors.lightBlueSoft;
    final badgeFg =
        isDark ? const Color(0xFFFB7185) : AppColors.lightBlueAccent;
    final scaledLabelHeight =
        MediaQuery.textScalerOf(context).scale(11.5) * 1.65;
    final sparksListHeight =
        math.max(88.0, (68.0 + scaledLabelHeight).ceilToDouble());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  'NEW SPARKS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.8,
                    color: inkColor,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: AppRadius.fullAll,
                ),
                child: Text(
                  '${sparks.length} matches',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SizedBox(
          height: sparksListHeight,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            itemCount: sparks.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.md),
            itemBuilder: (context, index) {
              final spark = sparks[index];
              return _SparkAvatarItem(
                spark: spark,
                isDark: isDark,
                onTap: () => onTapSpark(spark),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SparkAvatarItem extends StatelessWidget {
  const _SparkAvatarItem({
    required this.spark,
    required this.isDark,
    required this.onTap,
  });

  final SparkItem spark;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final canvasColor = isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final avatarBg =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;

    return Semantics(
      button: true,
      label: 'Spark ${spark.handle}',
      child: InkWell(
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onTap();
        },
        borderRadius: AppRadius.inputAll,
        child: SizedBox(
          width: 64,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: spark.ringColors,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: canvasColor,
                    shape: BoxShape.circle,
                  ),
                  child: Container(
                    width: 54,
                    height: 54,
                    decoration: BoxDecoration(
                      color: avatarBg,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      spark.initials,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: inkColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Text(
                spark.handle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                  color: inkColor,
                ),
              ),
            ],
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
