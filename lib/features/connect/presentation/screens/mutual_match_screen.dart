import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../domain/models/connect_models.dart';

/// Opens the full-screen Liquid Glass "It's a match" celebration screen when
/// two campus profiles spark on each other's cards.
Future<void> showMutualMatchScreen(
  BuildContext context, {
  required ConnectProfile profile,
  required VoidCallback onMessagePressed,
}) {
  final disableAnimations = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context, rootNavigator: true).push<void>(
    PageRouteBuilder<void>(
      opaque: true,
      transitionDuration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 260),
      reverseTransitionDuration: disableAnimations
          ? Duration.zero
          : const Duration(milliseconds: 180),
      pageBuilder: (routeContext, _, _) => MutualMatchScreen(
        profile: profile,
        onMessagePressed: () {
          Navigator.of(routeContext).pop();
          onMessagePressed();
        },
        onKeepSwiping: () => Navigator.of(routeContext).pop(),
      ),
      transitionsBuilder: (_, animation, _, child) {
        if (disableAnimations) return child;
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    ),
  );
}

/// Full-screen "It's a match" celebration view matching the Trashly Liquid
/// Glass Dark & Light designs with merging mini cards, central crimson heart,
/// shared-deck highlight, and anonymous chat CTA.
class MutualMatchScreen extends ConsumerStatefulWidget {
  const MutualMatchScreen({
    super.key,
    required this.profile,
    required this.onMessagePressed,
    required this.onKeepSwiping,
  });

  final ConnectProfile profile;
  final VoidCallback onMessagePressed;
  final VoidCallback onKeepSwiping;

  @override
  ConsumerState<MutualMatchScreen> createState() => _MutualMatchScreenState();
}

class _MutualMatchScreenState extends ConsumerState<MutualMatchScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _ambientController;
  bool _startedAmbient = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isFlutterTest =
        !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
    if (disableAnimations || isFlutterTest) {
      _entryController.value = 1.0;
      _ambientController.stop();
      _startedAmbient = false;
    } else if (!_startedAmbient) {
      _startedAmbient = true;
      unawaited(_entryController.forward());
      unawaited(_ambientController.repeat(reverse: true));
    }
  }

  @override
  void dispose() {
    _entryController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  String _initialsFromHandle(String handle) {
    final cleaned = handle.replaceAll('@', '').replaceAll('_', ' ').trim();
    if (cleaned.isEmpty) return 'TR';
    final parts = cleaned.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return cleaned.substring(0, math.min(2, cleaned.length)).toUpperCase();
  }

  String _resolveCommonGround({
    required List<String> myVibes,
    required String myPromptAnswer,
    required ConnectProfile peer,
  }) {
    final peerVibeMap = <String, String>{
      for (final v in peer.vibeTags) v.trim().toLowerCase(): v.trim(),
    };
    final sharedVibes = <String>[];
    for (final vibe in myVibes) {
      final match = peerVibeMap[vibe.trim().toLowerCase()];
      if (match != null && !sharedVibes.contains(match)) {
        sharedVibes.add(match);
      }
    }
    if (sharedVibes.isNotEmpty) {
      return sharedVibes.take(3).join(' · ');
    }

    final peerPrompt =
        peer.prompts.isNotEmpty ? peer.prompts.first.answer.trim() : '';
    final cleanMine = myPromptAnswer.trim();
    if (cleanMine.isNotEmpty && peerPrompt.isNotEmpty) {
      return '$cleanMine & $peerPrompt';
    }
    if (peerPrompt.isNotEmpty) return peerPrompt;
    if (cleanMine.isNotEmpty) return cleanMine;
    return 'Mutual spark on Campus Connect';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canvasColor =
        isDark ? const Color(0xFF07080D) : const Color(0xFFF4F5F9);
    final inkPrimary =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);
    final inkSecondary =
        isDark ? const Color(0xFFDCE2EE) : const Color(0xFF334155);
    final inkMuted =
        isDark ? const Color(0xFFB8C0D2) : const Color(0xFF5B6478);

    final userProfile = ref.watch(profileProvider);
    final sessionUser = ref.watch(sessionProvider.select((s) => s.user));
    final rawMyHandle = userProfile.handle.trim().isNotEmpty
        ? userProfile.handle.trim()
        : sessionUser.handle.trim();
    final myHandle = rawMyHandle.isEmpty
        ? '@you'
        : (rawMyHandle.startsWith('@') ? rawMyHandle : '@$rawMyHandle');
    final myEmoji = userProfile.avatarEmoji.trim().isNotEmpty
        ? userProfile.avatarEmoji.trim()
        : sessionUser.avatarEmoji.trim();
    final myPromptLabel = userProfile.leadPromptLabel.trim().isNotEmpty
        ? userProfile.leadPromptLabel.trim().toUpperCase()
        : 'CAMPUS DECK';
    final myPromptAnswer = userProfile.leadPromptAnswer.trim().isNotEmpty
        ? userProfile.leadPromptAnswer.trim()
        : 'Ready to spark tonight';

    final peer = widget.profile;
    final peerHandle = peer.handle.trim().isEmpty
        ? '@campus'
        : (peer.handle.startsWith('@') ? peer.handle : '@${peer.handle}');
    final peerPromptLabel = peer.prompts.isNotEmpty &&
            peer.prompts.first.label.trim().isNotEmpty
        ? peer.prompts.first.label.trim().toUpperCase()
        : 'CAMPUS SPOT';
    final peerPromptAnswer = peer.prompts.isNotEmpty &&
            peer.prompts.first.answer.trim().isNotEmpty
        ? peer.prompts.first.answer.trim()
        : 'Verified campus card';

    final commonGround = _resolveCommonGround(
      myVibes: userProfile.vibeChips,
      myPromptAnswer: userProfile.leadPromptAnswer,
      peer: peer,
    );

    return Scaffold(
      backgroundColor: canvasColor,
      body: Stack(
        children: <Widget>[
          Positioned.fill(child: _MatchAmbientOrbs(isDark: isDark)),
          SafeArea(
            child: Column(
              children: <Widget>[
                // Slim Liquid Glass Header
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: AppRadius.fullAll,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark
                            ? <Color>[
                                Colors.white.withValues(alpha: 0.085),
                                Colors.white.withValues(alpha: 0.032),
                              ]
                            : <Color>[
                                Colors.white.withValues(alpha: 0.88),
                                Colors.white.withValues(alpha: 0.72),
                              ],
                      ),
                      border: Border.all(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.14)
                            : const Color(0x1A0F172A),
                        width: 1,
                      ),
                    ),
                    child: SizedBox(
                      height: 48,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Semantics(
                              button: true,
                              label: 'Back to Connect',
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  borderRadius: AppRadius.fullAll,
                                  onTap: () {
                                    unawaited(HapticFeedback.lightImpact());
                                    widget.onKeepSwiping();
                                  },
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minWidth: AppSpacing.minTouchTarget,
                                      minHeight: AppSpacing.minTouchTarget,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          Icon(
                                            Icons.chevron_left,
                                            size: 20,
                                            color: inkPrimary,
                                          ),
                                          Text(
                                            'Connect',
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: inkPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Flexible(
                              child: Text(
                                'Mutual Spark',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: inkPrimary,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _MatchMiniAvatar(
                                emoji: myEmoji,
                                initials: _initialsFromHandle(myHandle),
                                size: 32,
                                isDark: isDark,
                                useCrimsonGradient: false,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Scrollable Match Hero
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 360),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            SizedBox(
                              width: double.infinity,
                              height: 236,
                              child: AnimatedBuilder(
                                animation: Listenable.merge(
                                  <Listenable>[
                                    _entryController,
                                    _ambientController,
                                  ],
                                ),
                                builder: (context, _) {
                                  final t = Curves.easeOutCubic
                                      .transform(_entryController.value);
                                  final floatY =
                                      math.sin(_ambientController.value * math.pi) *
                                          -7.0;
                                  final heartScale = _entryController.value < 1.0
                                      ? Tween<double>(begin: 0.55, end: 1.0)
                                          .transform(
                                            Curves.elasticOut.transform(
                                              _entryController.value
                                                  .clamp(0.0, 1.0),
                                            ),
                                          )
                                      : 1.0 +
                                          (_ambientController.value * 0.05);

                                  return Stack(
                                    alignment: Alignment.center,
                                    clipBehavior: Clip.none,
                                    children: <Widget>[
                                      // Confetti particles
                                      _ConfettiDot(
                                        top: 10 + floatY * 0.9,
                                        left: 24,
                                        size: 10,
                                        color: const Color(0xFFE5232F),
                                        isCircle: true,
                                      ),
                                      _ConfettiDot(
                                        top: 22 - floatY * 0.7,
                                        right: 32,
                                        size: 8,
                                        color: const Color(0xFFFBBF24),
                                        isCircle: true,
                                      ),
                                      _ConfettiDot(
                                        bottom: 24 + floatY * 0.8,
                                        left: 34,
                                        size: 8,
                                        color: const Color(0xFF818CF8),
                                        isCircle: false,
                                      ),
                                      _ConfettiDot(
                                        bottom: 16 - floatY * 0.8,
                                        right: 28,
                                        size: 10,
                                        color: const Color(0xFFFF6B74),
                                        isCircle: false,
                                      ),
                                      _ConfettiDot(
                                        top: 56 + floatY * 0.5,
                                        left: 8,
                                        size: 6,
                                        color: isDark
                                            ? Colors.white.withValues(alpha: 0.8)
                                            : const Color(0xFF0F172A)
                                                .withValues(alpha: 0.25),
                                        isCircle: true,
                                      ),
                                      _ConfettiDot(
                                        top: 64 - floatY * 0.5,
                                        right: 12,
                                        size: 6,
                                        color: const Color(0xFFFBBF24)
                                            .withValues(alpha: 0.9),
                                        isCircle: true,
                                      ),

                                      // Left Mini Card (You)
                                      Transform.translate(
                                        offset: Offset(
                                          -54 - (34 * (1.0 - t)),
                                          0,
                                        ),
                                        child: Transform.rotate(
                                          angle: (-7 - 7 * (1.0 - t)) *
                                              math.pi /
                                              180,
                                          child: Transform.scale(
                                            scale: 0.92 + (0.08 * t),
                                            child: _MatchMiniCard(
                                              handle: myHandle,
                                              subtitle: 'You',
                                              avatarEmoji: myEmoji,
                                              initials: _initialsFromHandle(
                                                myHandle,
                                              ),
                                              promptLabel: myPromptLabel,
                                              promptAnswer: myPromptAnswer,
                                              accentColor:
                                                  const Color(0xFFE5232F),
                                              labelColor: isDark
                                                  ? const Color(0xFFFF8A91)
                                                  : const Color(0xFFB91C1C),
                                              isDark: isDark,
                                              useCrimsonAvatar: false,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Right Mini Card (Match)
                                      Transform.translate(
                                        offset: Offset(
                                          54 + (34 * (1.0 - t)),
                                          0,
                                        ),
                                        child: Transform.rotate(
                                          angle: (7 + 7 * (1.0 - t)) *
                                              math.pi /
                                              180,
                                          child: Transform.scale(
                                            scale: 0.92 + (0.08 * t),
                                            child: _MatchMiniCard(
                                              handle: peerHandle,
                                              subtitle: peer.genderLabel,
                                              avatarEmoji: peer.emoji,
                                              initials: _initialsFromHandle(
                                                peerHandle,
                                              ),
                                              promptLabel: peerPromptLabel,
                                              promptAnswer: peerPromptAnswer,
                                              accentColor:
                                                  const Color(0xFFFBBF24),
                                              labelColor: isDark
                                                  ? const Color(0xFFFBBF24)
                                                  : const Color(0xFFB45309),
                                              isDark: isDark,
                                              useCrimsonAvatar: true,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Center Merging Heart
                                      Transform.scale(
                                        scale: heartScale,
                                        child: Container(
                                          width: 64,
                                          height: 64,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            gradient: const LinearGradient(
                                              begin: Alignment.topLeft,
                                              end: Alignment.bottomRight,
                                              colors: <Color>[
                                                Color(0xFFD91E2A),
                                                Color(0xFFB91C1C),
                                              ],
                                            ),
                                            border: Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.40),
                                              width: 1.5,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.favorite,
                                            size: 30,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ),
                            const SizedBox(height: 18),
                            Text(
                              "It's a match",
                              textAlign: TextAlign.center,
                              style: AppTypography.playfairQuote(
                                fontSize: 38,
                                color: inkPrimary,
                              ).copyWith(
                                fontWeight: FontWeight.w700,
                                height: 1.1,
                                letterSpacing: -0.7,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 300),
                              child: Text.rich(
                                TextSpan(
                                  text: 'You and ',
                                  children: <InlineSpan>[
                                    TextSpan(
                                      text: peerHandle,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: inkPrimary,
                                      ),
                                    ),
                                    const TextSpan(
                                      text:
                                          " both sparked on each other's cards.",
                                    ),
                                  ],
                                ),
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14,
                                  height: 1.5,
                                  color: inkSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 20),
                            // Common Ground Pill
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(24),
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: isDark
                                      ? <Color>[
                                          Colors.white.withValues(alpha: 0.085),
                                          Colors.white.withValues(alpha: 0.032),
                                        ]
                                      : <Color>[
                                          Colors.white.withValues(alpha: 0.90),
                                          Colors.white.withValues(alpha: 0.72),
                                        ],
                                ),
                                border: Border.all(
                                  color: const Color(0xFFE5232F)
                                      .withValues(alpha: isDark ? 0.40 : 0.28),
                                  width: 1,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Icon(
                                        Icons.link,
                                        size: 15,
                                        color: isDark
                                            ? const Color(0xFFFF8A91)
                                            : const Color(0xFFB91C1C),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'SHARED IN YOUR DECKS',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.0,
                                            color: isDark
                                                ? const Color(0xFFFF8A91)
                                                : const Color(0xFFB91C1C),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    commonGround,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.playfairQuote(
                                      fontSize: 16,
                                      color: inkPrimary,
                                    ).copyWith(
                                      fontWeight: FontWeight.w600,
                                      height: 1.3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Icon(
                                  Icons.shield_outlined,
                                  size: 14,
                                  color: isDark
                                      ? const Color(0xFFFF8A91)
                                      : const Color(0xFFB91C1C),
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    'Double-blind anonymity active',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: inkMuted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                // Footer CTAs
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Semantics(
                        button: true,
                        label: 'Start chatting anonymously',
                        child: Material(
                          color: Colors.transparent,
                          child: Ink(
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.fullAll,
                              gradient: const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: <Color>[
                                  Color(0xFFD91E2A),
                                  Color(0xFFB91C1C),
                                ],
                              ),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.34),
                                width: 1,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: AppRadius.fullAll,
                              onTap: () {
                                unawaited(HapticFeedback.mediumImpact());
                                widget.onMessagePressed();
                              },
                              child: const SizedBox(
                                height: 54,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 16),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: <Widget>[
                                      Icon(
                                        Icons.chat_bubble_outline,
                                        size: 19,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 8),
                                      Flexible(
                                        child: Text(
                                          'Start chatting anonymously',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w700,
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
                      ),
                      const SizedBox(height: 12),
                      Semantics(
                        button: true,
                        label: 'Keep swiping',
                        child: Material(
                          color: Colors.transparent,
                          child: Ink(
                            decoration: BoxDecoration(
                              borderRadius: AppRadius.fullAll,
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: isDark
                                    ? <Color>[
                                        Colors.white.withValues(alpha: 0.085),
                                        Colors.white.withValues(alpha: 0.032),
                                      ]
                                    : <Color>[
                                        Colors.white.withValues(alpha: 0.88),
                                        Colors.white.withValues(alpha: 0.70),
                                      ],
                              ),
                              border: Border.all(
                                color: isDark
                                    ? Colors.white.withValues(alpha: 0.14)
                                    : const Color(0x1A0F172A),
                                width: 1,
                              ),
                            ),
                            child: InkWell(
                              borderRadius: AppRadius.fullAll,
                              onTap: () {
                                unawaited(HapticFeedback.lightImpact());
                                widget.onKeepSwiping();
                              },
                              child: SizedBox(
                                height: 50,
                                child: Center(
                                  child: Text(
                                    'Keep swiping',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: inkSecondary,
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
        ],
      ),
    );
  }
}

class _MatchMiniCard extends StatelessWidget {
  const _MatchMiniCard({
    required this.handle,
    required this.subtitle,
    required this.avatarEmoji,
    required this.initials,
    required this.promptLabel,
    required this.promptAnswer,
    required this.accentColor,
    required this.labelColor,
    required this.isDark,
    required this.useCrimsonAvatar,
  });

  final String handle;
  final String subtitle;
  final String avatarEmoji;
  final String initials;
  final String promptLabel;
  final String promptAnswer;
  final Color accentColor;
  final Color labelColor;
  final bool isDark;
  final bool useCrimsonAvatar;

  @override
  Widget build(BuildContext context) {
    final inkPrimary =
        isDark ? const Color(0xFFF5F7FA) : const Color(0xFF0E1117);
    final inkMuted =
        isDark ? const Color(0xFFB8C0D2) : const Color(0xFF5B6478);

    return Container(
      width: 142,
      height: 196,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const <Color>[Color(0xF0181C2C), Color(0xF50C0E16)]
              : const <Color>[Color(0xF5FFFFFF), Color(0xE0FFFFFF)],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.18)
              : const Color(0x1F0F172A),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Row(
            children: <Widget>[
              _MatchMiniAvatar(
                emoji: avatarEmoji,
                initials: initials,
                size: 32,
                isDark: isDark,
                useCrimsonGradient: useCrimsonAvatar,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      handle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: inkPrimary,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        color: inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                promptLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: labelColor,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                promptAnswer,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.playfairQuote(
                  fontSize: 13,
                  color: inkPrimary,
                ).copyWith(
                  fontWeight: FontWeight.w600,
                  height: 1.25,
                ),
              ),
            ],
          ),
          Container(
            height: 4,
            width: 40,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.72),
              borderRadius: AppRadius.fullAll,
            ),
          ),
        ],
      ),
    );
  }
}

class _MatchMiniAvatar extends StatelessWidget {
  const _MatchMiniAvatar({
    required this.emoji,
    required this.initials,
    required this.size,
    required this.isDark,
    required this.useCrimsonGradient,
  });

  final String emoji;
  final String initials;
  final double size;
  final bool isDark;
  final bool useCrimsonGradient;

  @override
  Widget build(BuildContext context) {
    final trimmedEmoji = emoji.trim();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: useCrimsonGradient
              ? const <Color>[Color(0xFFE5232F), Color(0xFF7F1D1D)]
              : const <Color>[Color(0xFF3A47A6), Color(0xFF171D42)],
        ),
        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.25 : 0.85),
          width: 1,
        ),
      ),
      child: Text(
        trimmedEmoji.isNotEmpty ? trimmedEmoji : initials,
        style: TextStyle(
          fontSize: trimmedEmoji.isNotEmpty ? size * 0.48 : size * 0.34,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}

class _ConfettiDot extends StatelessWidget {
  const _ConfettiDot({
    this.top,
    this.bottom,
    this.left,
    this.right,
    required this.size,
    required this.color,
    required this.isCircle,
  });

  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final Color color;
  final bool isCircle;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: Transform.rotate(
        angle: isCircle ? 0 : 0.45,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: isCircle ? null : BorderRadius.circular(2),
          ),
        ),
      ),
    );
  }
}

class _MatchAmbientOrbs extends StatelessWidget {
  const _MatchAmbientOrbs({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          Positioned(
            top: 40,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 380,
                height: 380,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: <Color>[
                      const Color(0xFFE5232F)
                          .withValues(alpha: isDark ? 0.28 : 0.16),
                      const Color(0xFFE5232F).withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 260,
            left: -100,
            child: Container(
              width: 280,
              height: 280,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFF4F5FD9)
                        .withValues(alpha: isDark ? 0.24 : 0.14),
                    const Color(0xFF4F5FD9).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 60,
            right: -95,
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[
                    const Color(0xFFF59E0B)
                        .withValues(alpha: isDark ? 0.16 : 0.12),
                    const Color(0xFFF59E0B).withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
