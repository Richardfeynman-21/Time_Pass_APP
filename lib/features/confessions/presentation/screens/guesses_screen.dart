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
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../domain/models/confession_models.dart';
import '../providers/confession_provider.dart';
import '../widgets/confession_glass_style.dart';

/// View Replies / Guesses detail screen matching the Liquid Glass Dark & Light
/// templates for a single confession, with a docked sticky anonymous reply bar
/// matching the Thread and Messages composers.
class GuessesScreen extends ConsumerStatefulWidget {
  const GuessesScreen({
    super.key,
    required this.confessionId,
    this.autoFocusReply = false,
  });

  final String confessionId;
  final bool autoFocusReply;

  @override
  ConsumerState<GuessesScreen> createState() => _GuessesScreenState();
}

class _GuessesScreenState extends ConsumerState<GuessesScreen> {
  final TextEditingController _replyController = TextEditingController();
  final FocusNode _replyFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();

  bool _isLoading = false;
  bool _isSending = false;
  String? _errorMessage;
  String? _replyError;
  bool _didAutoFocus = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_fetchDetail());
      _maybeAutoFocus();
    });
  }

  @override
  void dispose() {
    _replyController.dispose();
    _replyFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _maybeAutoFocus() {
    if (!widget.autoFocusReply || _didAutoFocus || !mounted) return;
    if (ref.read(sessionProvider).isGenderMissing) return;
    final hasItem = ref
        .read(confessionsProvider)
        .confessions
        .any((c) => c.id == widget.confessionId);
    if (!hasItem) return;
    _didAutoFocus = true;
    _replyFocusNode.requestFocus();
  }

  Future<void> _fetchDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    final err = await ref
        .read(confessionsProvider.notifier)
        .loadConfessionDetail(widget.confessionId);
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _errorMessage = err;
    });
    _maybeAutoFocus();
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.confessions);
      }
      return;
    }
    Navigator.maybeOf(context)?.maybePop();
  }

  void _focusReplyComposer() {
    _replyFocusNode.requestFocus();
  }

  Future<void> _handleSendReply() async {
    if (_isSending) return;
    setState(() => _isSending = true);
    final error = await ref.read(confessionsProvider.notifier).submitGuess(
          confessionId: widget.confessionId,
          rawGuess: _replyController.text,
        );
    if (!mounted) return;
    if (error != null) {
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _isSending = false;
        _replyError = error;
      });
      return;
    }

    unawaited(HapticFeedback.lightImpact());
    _replyController.clear();
    setState(() {
      _isSending = false;
      _replyError = null;
    });
    showStitchToast(
      context,
      'Guess added anonymously.',
      icon: Icons.check_circle,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor = ConfessionGlassStyle.canvasColor(isDark);
    final isGenderMissing = ref.watch(
      sessionProvider.select((s) => s.isGenderMissing),
    );

    final ConfessionItem? item = ref.watch(
      confessionsProvider.select((state) {
        for (final entry in state.confessions) {
          if (entry.id == widget.confessionId) {
            return entry;
          }
        }
        return null;
      }),
    );

    final customClues = item?.customClues;
    final showReplyBar = item != null && !isGenderMissing;

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: canvasColor,
      body: Stack(
        children: <Widget>[
          const Positioned.fill(child: ConfessionsAmbientBackdrop()),
          Column(
            children: <Widget>[
              _GuessesGlassHeader(
                confessionNumber: item?.number,
                guessCount: item?.guessCount ?? 0,
                onBack: () => _handleBack(context),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  bottom: false,
                  child: item == null
                      ? (_isLoading
                          ? const SingleChildScrollView(
                              padding: EdgeInsets.all(AppSpacing.md),
                              child: TrashlyConfessionsSkeleton(itemCount: 2),
                            )
                          : Center(
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      _errorMessage ?? 'Confession not found',
                                      textAlign: TextAlign.center,
                                      style: textTheme.titleMedium?.copyWith(
                                        color: ConfessionGlassStyle.inkPrimary(
                                          isDark,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.md),
                                    TrashlyButton(
                                      label: _errorMessage != null
                                          ? 'Retry'
                                          : 'Back to Confessions',
                                      gradient: ConfessionGlassStyle
                                          .activeCrimsonGradient(),
                                      foregroundColor: Colors.white,
                                      borderColor:
                                          ConfessionGlassStyle.activePillBorder(
                                        isDark,
                                      ),
                                      onPressed: _errorMessage != null
                                          ? () => unawaited(_fetchDetail())
                                          : () => _handleBack(context),
                                    ),
                                  ],
                                ),
                              ),
                            ))
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final horizontalPadding =
                                constraints.maxWidth >= 720
                                    ? (constraints.maxWidth - 680) / 2
                                    : AppSpacing.md;

                            return ListView(
                              controller: _scrollController,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: EdgeInsets.fromLTRB(
                                horizontalPadding,
                                AppSpacing.sm,
                                horizontalPadding,
                                AppSpacing.lg,
                              ),
                              children: <Widget>[
                                _ConfessionRecapCard(
                                  item: item,
                                  customClues: customClues,
                                ),
                                const SizedBox(height: 18),
                                if (item.guesses.isEmpty)
                                  isGenderMissing
                                      ? const ReadOnlyGenderBanner(
                                          message:
                                              'No guesses yet · Account gender required to drop a guess',
                                        )
                                      : _GuessesEmptyState(
                                          onDropGuess: _focusReplyComposer,
                                        )
                                else ...<Widget>[
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: AppSpacing.xs,
                                    runSpacing: 4,
                                    children: <Widget>[
                                      Text(
                                        '${item.guessCount} ${item.guessCount == 1 ? 'reply' : 'replies'}',
                                        style: AppTypography.tabular(
                                          TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                ConfessionGlassStyle.inkPrimary(
                                              isDark,
                                            ),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        'RECENT GUESSES',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.7,
                                          color: ConfessionGlassStyle.inkMuted(
                                            isDark,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  for (var i = 0;
                                      i < item.guesses.length;
                                      i++) ...<Widget>[
                                    _LiquidReplyCard(
                                      guess: item.guesses[i],
                                      paletteIndex: i,
                                    ),
                                    if (i < item.guesses.length - 1)
                                      const SizedBox(height: 12),
                                  ],
                                ],
                              ],
                            );
                          },
                        ),
                ),
              ),
              if (item != null && isGenderMissing)
                const SafeArea(
                  top: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.xs,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: ReadOnlyGenderBanner(
                      message:
                          'View-only mode · Account gender required to reply',
                    ),
                  ),
                )
              else if (showReplyBar)
                _ConfessionStickyReplyBar(
                  confessionId: item.id,
                  confessionNumber: item.number,
                  controller: _replyController,
                  focusNode: _replyFocusNode,
                  isSending: _isSending,
                  errorText: _replyError,
                  onChanged: () {
                    if (_replyError != null) {
                      setState(() => _replyError = null);
                    }
                  },
                  onSend: () => unawaited(_handleSendReply()),
                )
              else
                const SafeArea(top: false, child: SizedBox.shrink()),
            ],
          ),
        ],
      ),
    );
  }
}

/// Docked sticky anonymous reply composer combining the flush keyboard-safe
/// ergonomics of [ThreadStickyReplyBar] with the tactile crimson pill styling
/// of [ChatComposerBar].
class _ConfessionStickyReplyBar extends StatefulWidget {
  const _ConfessionStickyReplyBar({
    required this.confessionId,
    required this.confessionNumber,
    required this.controller,
    required this.focusNode,
    required this.isSending,
    required this.onChanged,
    required this.onSend,
    this.errorText,
  });

  final String confessionId;
  final int confessionNumber;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool isSending;
  final VoidCallback onChanged;
  final VoidCallback onSend;
  final String? errorText;

  @override
  State<_ConfessionStickyReplyBar> createState() =>
      _ConfessionStickyReplyBarState();
}

class _ConfessionStickyReplyBarState extends State<_ConfessionStickyReplyBar> {
  bool _hasText = false;
  bool _sendPressed = false;

  @override
  void initState() {
    super.initState();
    _hasText = widget.controller.text.trim().isNotEmpty;
    widget.controller.addListener(_syncHasText);
  }

  @override
  void didUpdateWidget(covariant _ConfessionStickyReplyBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_syncHasText);
      widget.controller.addListener(_syncHasText);
      _hasText = widget.controller.text.trim().isNotEmpty;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncHasText);
    super.dispose();
  }

  void _syncHasText() {
    final next = widget.controller.text.trim().isNotEmpty;
    if (next != _hasText) {
      setState(() => _hasText = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final barBg = isDark
        ? ConfessionGlassStyle.canvasColor(true).withValues(alpha: 0.96)
        : ConfessionGlassStyle.canvasColor(false).withValues(alpha: 0.96);
    final pillBg = isDark ? const Color(0xFF1A1B23) : Colors.white;
    final topBorder = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : const Color(0xFF0B0D14).withValues(alpha: 0.07);
    final activeAccent =
        isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose;
    final pillBorder = widget.errorText != null
        ? colors.error
        : (_hasText
            ? activeAccent.withValues(alpha: 0.55)
            : (isDark
                ? Colors.white.withValues(alpha: 0.12)
                : const Color(0xFF0B0D14).withValues(alpha: 0.10)));
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = ConfessionGlassStyle.inkMuted(isDark);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: barBg,
        border: Border(top: BorderSide(color: topBorder, width: 0.5)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm + 4,
            7,
            AppSpacing.sm + 4,
            8,
          ),
          child: Center(
            heightFactor: 1.0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AnimatedSize(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.bottomCenter,
                    child: widget.errorText != null
                        ? Padding(
                            padding: const EdgeInsets.only(
                              left: 14,
                              right: 14,
                              bottom: 6,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.error_outline,
                                  size: 14,
                                  color: colors.error,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    widget.errorText!,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: colors.error,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.only(left: 14, right: 3),
                    decoration: BoxDecoration(
                      color: pillBg,
                      borderRadius: AppRadius.pillAll,
                      border: Border.all(
                        color: pillBorder,
                        width: widget.errorText != null || _hasText ? 1.2 : 1,
                      ),
                      boxShadow: isDark
                          ? null
                          : <BoxShadow>[
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 12,
                                offset: const Offset(0, 2),
                              ),
                            ],
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.lock_outline,
                          size: 16,
                          color: _hasText ? activeAccent : inkMuted,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Expanded(
                          child: TextField(
                            key: ValueKey<String>(
                              'confession_reply_field_${widget.confessionId}',
                            ),
                            controller: widget.controller,
                            focusNode: widget.focusNode,
                            minLines: 1,
                            maxLines: 4,
                            textInputAction: TextInputAction.send,
                            onChanged: (_) => widget.onChanged(),
                            onSubmitted: widget.isSending
                                ? null
                                : (_) => widget.onSend(),
                            style: TextStyle(
                              fontSize: 14.5,
                              height: 1.28,
                              color: inkPrimary,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: false,
                              constraints: const BoxConstraints(),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              hintText:
                                  'Reply anonymously to #${widget.confessionNumber}…',
                              hintStyle: TextStyle(
                                fontSize: 14,
                                height: 1.28,
                                color: inkMuted,
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        if (widget.isSending)
                          const SizedBox(
                            width: AppSpacing.minTouchTarget,
                            height: AppSpacing.minTouchTarget,
                            child: Center(
                              child: SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                          )
                        else
                          Semantics(
                            button: true,
                            label: 'Send reply',
                            child: AnimatedScale(
                              scale: _sendPressed ? 0.90 : 1.0,
                              duration: const Duration(milliseconds: 100),
                              curve: Curves.easeOutCubic,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  onTapDown: (_) =>
                                      setState(() => _sendPressed = true),
                                  onTapCancel: () =>
                                      setState(() => _sendPressed = false),
                                  onTap: () {
                                    setState(() => _sendPressed = false);
                                    widget.onSend();
                                  },
                                  borderRadius: AppRadius.fullAll,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: AppSpacing.minTouchTarget,
                                      minHeight: AppSpacing.minTouchTarget,
                                    ),
                                    child: Center(
                                      widthFactor: 1.0,
                                      heightFactor: 1.0,
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 160),
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          gradient: _hasText
                                              ? ConfessionGlassStyle
                                                  .activeCrimsonGradient()
                                              : null,
                                          color: _hasText
                                              ? null
                                              : (isDark
                                                  ? Colors.white
                                                      .withValues(alpha: 0.12)
                                                  : const Color(0xFF0B0D14)
                                                      .withValues(alpha: 0.08)),
                                          shape: BoxShape.circle,
                                          border: _hasText
                                              ? Border.all(
                                                  color: ConfessionGlassStyle
                                                      .activePillBorder(isDark),
                                                  width: 1,
                                                )
                                              : null,
                                        ),
                                        alignment: Alignment.center,
                                        child: Icon(
                                          Icons.arrow_upward,
                                          size: 18,
                                          color: _hasText
                                              ? Colors.white
                                              : inkMuted,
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GuessesGlassHeader extends StatelessWidget {
  const _GuessesGlassHeader({
    required this.confessionNumber,
    required this.guessCount,
    required this.onBack,
  });

  final int? confessionNumber;
  final int guessCount;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        child: DecoratedBox(
          decoration: ConfessionGlassStyle.cardDecoration(
            isDark: isDark,
            radius: 999,
          ),
          child: SizedBox(
            height: 52,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: <Widget>[
                  TrashlyIconButton(
                    icon: Icons.arrow_back_ios_new,
                    semanticLabel: 'Back to Confessions',
                    iconSize: 18,
                    visualSize: 36,
                    backgroundColor: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFF0B0D14).withValues(alpha: 0.06),
                    borderColor: isDark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.transparent,
                    iconColor: isDark
                        ? const Color(0xFFDCE2EE)
                        : const Color(0xFF334155),
                    onPressed: onBack,
                  ),
                  Expanded(
                    child: Text(
                      'Guesses',
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: inkPrimary,
                      ),
                    ),
                  ),
                  if (confessionNumber != null) ...<Widget>[
                    ConfessionNumberPill(
                      label: '#$confessionNumber',
                      highlighted: true,
                    ),
                    const SizedBox(width: 4),
                  ],
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : const Color(0xFF0B0D14).withValues(alpha: 0.06),
                        borderRadius: AppRadius.fullAll,
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.transparent,
                          width: 1,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        child: Text(
                          '$guessCount',
                          style: AppTypography.tabular(
                            TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: guessCount > 0
                                  ? inkPrimary
                                  : ConfessionGlassStyle.inkMuted(isDark),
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
        ),
      ),
    );
  }
}

class _ConfessionRecapCard extends StatelessWidget {
  const _ConfessionRecapCard({
    required this.item,
    this.customClues,
  });

  final ConfessionItem item;
  final List<String>? customClues;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = ConfessionGlassStyle.inkMuted(isDark);
    final hasClues = (customClues != null && customClues!.isNotEmpty) ||
        item.firstLetterClue.isNotEmpty ||
        item.branchClue.isNotEmpty;

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        category: item.category,
        radius: 28,
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                ConfessionAvatarCircle(
                  itemKey: 'confession:${item.id}',
                  handle: item.authorHandle,
                  initials: confessionInitials(item.authorHandle),
                  avatarEmoji: item.authorAvatarEmoji,
                  size: 36,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        item.displayHeading,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: inkPrimary,
                        ),
                      ),
                      Text(
                        '${item.genderLabel} · ${item.timeAgo}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Flexible(
                  flex: 0,
                  child: ConfessionNumberPill(
                    label: '#${item.number}',
                    highlighted: item.isFeatured,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (!item.isAnonymousAuthor &&
                ConfessionTitleChip.shouldDisplay(
                  item.confessionTitle,
                )) ...<Widget>[
              ConfessionTitleChip(
                title: item.confessionTitle,
                category: item.category,
              ),
              const SizedBox(height: 10),
            ],
            Text(
              formatConfessionQuote(item.body),
              style: AppTypography.playfairQuote(
                fontSize: 18,
                color: inkPrimary,
              ).copyWith(height: 1.38, fontWeight: FontWeight.w500),
            ),
            if (hasClues) ...<Widget>[
              const SizedBox(height: 14),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Text(
                    'CLUES',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: inkMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConfessionCluesWrap(item: item, customClues: customClues),
            ],
          ],
        ),
      ),
    );
  }
}

class _LiquidReplyCard extends StatelessWidget {
  const _LiquidReplyCard({
    required this.guess,
    required this.paletteIndex,
  });

  final ConfessionGuess guess;
  final int paletteIndex;

  static const List<List<Color>> _avatarGradients = <List<Color>>[
    <Color>[Color(0xFF3A47A6), Color(0xFF171D42)],
    <Color>[Color(0xFFD91E2A), Color(0xFF4F5FD9)],
    <Color>[Color(0xFF0F766E), Color(0xFF1E3A8A)],
  ];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final inkPrimary = ConfessionGlassStyle.inkPrimary(isDark);
    final inkMuted = ConfessionGlassStyle.inkMuted(isDark);
    final inkBody = ConfessionGlassStyle.inkBody(isDark);
    final gradient = _avatarGradients[paletteIndex % _avatarGradients.length];
    final initials = _initialsForAlias(guess.alias);

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        radius: 24,
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradient,
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: isDark ? 0.2 : 0.9),
                      width: 1,
                    ),
                  ),
                  child: Text(
                    initials,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        guess.alias,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: inkPrimary,
                        ),
                      ),
                      Text(
                        guess.timeAgo,
                        style: AppTypography.tabular(
                          TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: inkMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: 'Guessed ',
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: inkMuted,
                    ),
                  ),
                  TextSpan(
                    text: guess.guessText,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: inkBody,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GuessesEmptyState extends StatelessWidget {
  const _GuessesEmptyState({required this.onDropGuess});

  final VoidCallback onDropGuess;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return DecoratedBox(
      decoration: ConfessionGlassStyle.cardDecoration(
        isDark: isDark,
        radius: 28,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TrashlyAvatar(
              initials: '?',
              size: 56,
              backgroundColor: isDark
                  ? const Color(0xFFE5232F).withValues(alpha: 0.16)
                  : const Color(0xFFFFE4E6),
              borderColor: isDark
                  ? const Color(0xFFFF5A65).withValues(alpha: 0.35)
                  : const Color(0xFFFDA4AF),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'No guesses yet',
              textAlign: TextAlign.center,
              style: AppTypography.playfairQuote(
                fontSize: 20,
                color: ConfessionGlassStyle.inkPrimary(isDark),
              ).copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: AppSpacing.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 240),
              child: Text(
                'Be the first to drop a guess on this confession.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: ConfessionGlassStyle.inkMuted(isDark),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TrashlyButton(
              label: 'Drop a guess',
              size: TrashlyButtonSize.compact,
              gradient: ConfessionGlassStyle.activeCrimsonGradient(),
              foregroundColor: Colors.white,
              borderColor: ConfessionGlassStyle.activePillBorder(isDark),
              onPressed: onDropGuess,
            ),
          ],
        ),
      ),
    );
  }
}

String _initialsForAlias(String alias) {
  final cleaned = alias.replaceAll('#', '').trim();
  if (cleaned.isEmpty) {
    return '?';
  }
  final digits = cleaned.replaceAll(RegExp(r'\D'), '');
  if (digits.isNotEmpty) {
    return digits.length >= 2 ? digits.substring(0, 2) : digits;
  }
  return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
}
