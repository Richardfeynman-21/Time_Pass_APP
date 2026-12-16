import 'dart:async' show unawaited;
import 'dart:io' show File, Platform;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/media/audio_playback_adapter.dart';
import '../../../../core/media/media_upload_service.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/realtime_service.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/coming_soon_view.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_media_editor.dart';
import '../../../../core/widgets/trashly_skeleton.dart';
import '../../../audio/domain/models/audio_models.dart';
import '../../../audio/presentation/providers/audio_provider.dart';
import '../../../audio/presentation/widgets/whisper_recorder_card.dart';
import '../../domain/models/messages_models.dart';
import '../providers/messages_provider.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/chat_composer_bar.dart';
import '../widgets/mutual_reveal_sheet.dart';

const List<String> _kReactionEmojis = <String>['❤️', '😂', '😮', '😢', '👍'];

bool get _isFlutterTest =>
    !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');
const List<String> _kQuickPickerEmojis = <String>[
  '😂',
  '❤️',
  '🔥',
  '😭',
  '😍',
  '🙌',
  '👀',
  '🎉',
  '🥺',
  '💯',
  '✨',
  '🫶',
];

/// Stitch 1-on-1 conversation screen (`07`/`24`/`25` Light & `55`/`56`/`57` Dark)
/// with long-press reaction overlay, live typing indicator, and mutual reveal.
class ChatRevealScreen extends ConsumerStatefulWidget {
  const ChatRevealScreen({
    super.key,
    required this.chatId,
  });

  final String chatId;

  @override
  ConsumerState<ChatRevealScreen> createState() => _ChatRevealScreenState();
}

class _ChatRevealScreenState extends ConsumerState<ChatRevealScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _isSearchActive = false;
  String _searchQuery = '';
  ChatMessage? _replyingTo;
  bool _isUploadingMedia = false;
  bool _isLoadingOlder = false;
  AudioPlaybackAdapter? _audioPlayback;
  String? _playingAudioMessageId;
  double _audioProgress = 0.0;
  SessionNotifier? _sessionNotifier;
  RealtimeService? _realtimeService;

  @override
  void initState() {
    super.initState();
    _sessionNotifier = ref.read(sessionProvider.notifier);
    _realtimeService = ref.read(realtimeServiceProvider);
    _scheduleEnterChat();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void didUpdateWidget(covariant ChatRevealScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chatId != widget.chatId) {
      _realtimeService?.stopTyping(oldWidget.chatId);
      unawaited(_stopMessageAudio());
      setState(() {
        _replyingTo = null;
        _isSearchActive = false;
        _searchController.clear();
      });
      _scheduleEnterChat();
    }
  }

  @override
  void dispose() {
    final leavingChatId = widget.chatId;
    final sessionNotifier = _sessionNotifier;
    final realtimeService = _realtimeService;
    unawaited(_audioPlayback?.dispose());
    _audioPlayback = null;
    unawaited(
      Future<void>.microtask(() {
        sessionNotifier?.setActiveChatId(null);
        realtimeService?.stopTyping(leavingChatId);
      }),
    );
    _searchController
      ..removeListener(_onSearchChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _stopMessageAudio() async {
    await _audioPlayback?.stop();
    if (!mounted) return;
    if (_playingAudioMessageId != null || _audioProgress != 0.0) {
      setState(() {
        _playingAudioMessageId = null;
        _audioProgress = 0.0;
      });
    }
  }

  Future<void> _toggleMessageAudio(ChatMessage msg) async {
    if (_playingAudioMessageId == msg.id) {
      await _stopMessageAudio();
      return;
    }

    await _audioPlayback?.stop();
    if (!mounted) return;

    final source = await ref
        .read(mediaUploadServiceProvider)
        .resolvePlayableAudioSource(
          audioUrl: msg.audioUrl,
          mediaId: msg.audioMediaId,
        );
    if (!mounted) return;

    if (source == null) {
      showStitchToast(
        context,
        'Audio is unavailable for this voice note.',
        icon: Icons.error_outline,
      );
      setState(() {
        _playingAudioMessageId = null;
        _audioProgress = 0.0;
      });
      return;
    }

    setState(() {
      _playingAudioMessageId = msg.id;
      _audioProgress = 0.0;
    });

    _audioPlayback ??= ref.read(audioPlaybackAdapterFactoryProvider)();
    Future<void> playFromSource(AudioStreamSource target) {
      return _audioPlayback!.playUrl(
        target.url,
        headers: target.headers,
        onProgress: (progress) {
          if (!mounted || _playingAudioMessageId != msg.id) return;
          setState(() => _audioProgress = progress);
        },
        onCompleted: () {
          if (!mounted || _playingAudioMessageId != msg.id) return;
          setState(() {
            _playingAudioMessageId = null;
            _audioProgress = 0.0;
          });
        },
        onError: (message) {
          if (!mounted || _playingAudioMessageId != msg.id) return;
          setState(() {
            _playingAudioMessageId = null;
            _audioProgress = 0.0;
          });
          showStitchToast(context, message, icon: Icons.error_outline);
        },
      );
    }

    try {
      await playFromSource(source);
    } catch (_) {
      final mediaId = msg.audioMediaId?.trim() ?? '';
      if (mediaId.isNotEmpty) {
        final mediaService = ref.read(mediaUploadServiceProvider);
        final freshUrl = await mediaService.fetchAudioStreamUrl(mediaId);
        if (!mounted || _playingAudioMessageId != msg.id) return;
        if (freshUrl != null && freshUrl != source.url) {
          final freshSource =
              await mediaService.resolvePlayableAudioSource(audioUrl: freshUrl);
          if (!mounted || _playingAudioMessageId != msg.id) return;
          if (freshSource != null) {
            try {
              await playFromSource(freshSource);
              return;
            } catch (_) {}
          }
        }
      }
      if (!mounted) return;
      setState(() {
        _playingAudioMessageId = null;
        _audioProgress = 0.0;
      });
      showStitchToast(
        context,
        'Could not play voice note.',
        icon: Icons.error_outline,
      );
    }
  }

  void _onSearchChanged() {
    final next = _searchController.text.trim().toLowerCase();
    if (next != _searchQuery) {
      setState(() => _searchQuery = next);
    }
  }

  void _scheduleEnterChat() {
    final targetChatId = widget.chatId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.chatId != targetChatId) {
        return;
      }
      ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
      ref.read(sessionProvider.notifier).setActiveChatId(targetChatId);
      unawaited(() async {
        final notifier = ref.read(messagesProvider.notifier);
        final alreadyInState =
            ref.read(messagesProvider).conversationById(targetChatId) != null;
        if (alreadyInState) {
          unawaited(notifier.loadConversationDetail(targetChatId));
          unawaited(notifier.markConversationRead(targetChatId));
        } else {
          await notifier.loadConversationDetail(targetChatId);
          if (!mounted || widget.chatId != targetChatId) return;
          await notifier.markConversationRead(targetChatId);
        }
      }());
    });
  }

  void _openComingSoonScreen(ComingSoonScreen screen) {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => screen),
      ),
    );
  }

  void _openVoiceCallComingSoon() {
    _openComingSoonScreen(
      const ComingSoonScreen(
        appBarTitle: 'Voice Call',
        featureKey: 'voice_call',
        emblemIcon: Icons.call_rounded,
        title: 'Voice calling is coming soon',
        description:
            "We're building end-to-end encrypted, identity-safe voice calls so you can talk without exposing your number.",
        topLeftChip: ComingSoonChipSpec(
          icon: Icons.lock_outline,
          label: 'Encrypted Audio',
        ),
        topRightChip: ComingSoonChipSpec(
          icon: Icons.graphic_eq,
          label: 'Voice Masking',
        ),
        bottomLeftChip: ComingSoonChipSpec(
          icon: Icons.mic_none_outlined,
          label: 'Zero-Trace Calls',
        ),
        bottomRightChip: ComingSoonChipSpec(
          icon: Icons.verified_user_outlined,
          label: 'Mutual Consent',
        ),
        wishlistToastMessage: "You're on the voice call wishlist!",
        suggestionTopicHint: 'e.g., Voice Masking, Call Quality, Privacy',
        suggestionDomainLabel: 'Call Context (optional)',
        suggestionDomainHint: 'e.g., Anonymous chat, Revealed chat',
        suggestionQuestionHint:
            'e.g., Live pitch modulation, call timer, noise cancellation...',
      ),
    );
  }

  void _openVideoCallComingSoon() {
    _openComingSoonScreen(
      const ComingSoonScreen(
        appBarTitle: 'Video Call',
        featureKey: 'video_call',
        emblemIcon: Icons.videocam_rounded,
        title: 'Video calling is coming soon',
        description:
            "We're building private, encrypted video calls with optional privacy filters for after you match or reveal.",
        topLeftChip: ComingSoonChipSpec(
          icon: Icons.videocam_outlined,
          label: 'HD Video',
        ),
        topRightChip: ComingSoonChipSpec(
          icon: Icons.blur_on_outlined,
          label: 'Blur & Masks',
        ),
        bottomLeftChip: ComingSoonChipSpec(
          icon: Icons.lock_outline,
          label: 'E2E Encrypted',
        ),
        bottomRightChip: ComingSoonChipSpec(
          icon: Icons.verified_user_outlined,
          label: 'Mutual Consent',
        ),
        wishlistToastMessage: "You're on the video call wishlist!",
        suggestionTopicHint: 'e.g., Privacy Filters, HD Video, Audio',
        suggestionDomainLabel: 'Call Context (optional)',
        suggestionDomainHint: 'e.g., Anonymous chat, Revealed chat',
        suggestionQuestionHint:
            'e.g., Blur background, AR masks, low-bandwidth mode...',
      ),
    );
  }

  void _handleBack(BuildContext context) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      if (router.canPop()) {
        router.pop();
      } else {
        router.go(AppRoutes.messages);
      }
      return;
    }
    unawaited(Navigator.of(context).maybePop());
  }

  Future<void> _handleSendMessage(
    ChatConversation conversation,
    String rawText,
  ) async {
    final replyToId = _replyingTo?.id;
    ref.read(realtimeServiceProvider).stopTyping(conversation.id);
    if (replyToId != null) {
      setState(() {
        _replyingTo = null;
      });
    }
    final error = await ref.read(messagesProvider.notifier).sendMessage(
          conversation.id,
          rawText,
          replyToMessageId: replyToId,
        );
    if (!mounted) return;
    if (error != null) {
      showStitchToast(context, error, icon: Icons.error_outline);
    }
  }

  Future<void> _pickAndSendImage(
    ChatConversation conversation,
    ImageSource source,
  ) async {
    if (_isUploadingMedia) return;
    setState(() => _isUploadingMedia = true);
    try {
      final mediaService = ref.read(mediaUploadServiceProvider);
      final prepared = await mediaService.pickAndCompressImage(source);
      if (prepared == null) return;
      if (!mounted) return;
      final edited = await showTrashlyMediaEditor(
        context,
        initialMedia: prepared,
        mediaService: mediaService,
        confirmLabel: 'Send Photo',
      );
      if (edited == null || !mounted) return;
      showStitchToast(context, 'Uploading photo...', icon: Icons.cloud_upload_outlined);
      final uploaded = await mediaService.uploadViaPresign(
        media: edited,
        purpose: MediaUploadPurpose.chatImage,
      );
      final error = await ref.read(messagesProvider.notifier).sendMessage(
            conversation.id,
            '',
            replyToMessageId: _replyingTo?.id,
            mediaId: uploaded.mediaId,
          );
      if (!mounted) return;
      if (error != null) {
        showStitchToast(context, error, icon: Icons.error_outline);
      } else if (_replyingTo != null) {
        setState(() => _replyingTo = null);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showStitchToast(context, error.message, icon: Icons.error_outline);
      }
    } catch (error) {
      if (mounted) {
        showStitchToast(
          context,
          'Could not upload image. Please try again.',
          icon: Icons.error_outline,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingMedia = false);
      }
    }
  }

  Future<void> _openVoiceNoteSheet(ChatConversation conversation) async {
    ref.read(audioProvider.notifier).resetRecording();
    var isSending = false;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Consumer(
              builder: (context, sheetRef, _) {
                final audioState = sheetRef.watch(audioProvider);
                final isDark = Theme.of(context).brightness == Brightness.dark;
                final bg =
                    isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
                final borderColor = isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppColors.lightBorder;
                final isReady =
                    audioState.recordingStatus == RecordingStatus.readyToPublish &&
                        audioState.localFilePath != null;

                return SafeArea(
                  child: Container(
                    margin: const EdgeInsets.all(AppSpacing.md),
                    padding: const EdgeInsets.all(AppSpacing.md),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: AppRadius.cardAll,
                      border: Border.all(color: borderColor, width: 1),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        WhisperRecorderCard(
                          selectedMask: audioState.selectedMask,
                          recordingStatus: audioState.recordingStatus,
                          recordingElapsedSeconds:
                              audioState.recordingElapsedSeconds,
                          waveformBars: audioState.waveformBars,
                          isPreviewPlaying: audioState.isPreviewPlaying,
                          previewProgress: audioState.previewProgress,
                          errorMessage: audioState.errorMessage,
                          onSelectMask:
                              sheetRef.read(audioProvider.notifier).selectMask,
                          onToggleRecording: () => unawaited(
                            sheetRef
                                .read(audioProvider.notifier)
                                .toggleRecording(),
                          ),
                          onTogglePreview: () => unawaited(
                            sheetRef
                                .read(audioProvider.notifier)
                                .togglePreviewPlayback(),
                          ),
                          onResetRecording:
                              sheetRef.read(audioProvider.notifier).resetRecording,
                          onClose: () => Navigator.of(sheetContext).pop(),
                        ),
                        if (isReady) ...<Widget>[
                          const SizedBox(height: AppSpacing.md),
                          TrashlyButton(
                            label: isSending
                                ? 'Sending voice note...'
                                : 'Send Whisper Note',
                            isLoading: isSending,
                            isExpanded: true,
                            onPressed: isSending
                                ? null
                                : () => unawaited(() async {
                                      if (isSending || _isUploadingMedia) {
                                        return;
                                      }
                                      setSheetState(() => isSending = true);
                                      try {
                                        await _uploadAndSendVoiceNote(
                                          sheetContext,
                                          conversation,
                                          audioState,
                                        );
                                      } finally {
                                        if (sheetContext.mounted) {
                                          setSheetState(
                                            () => isSending = false,
                                          );
                                        }
                                      }
                                    }()),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _uploadAndSendVoiceNote(
    BuildContext sheetContext,
    ChatConversation conversation,
    AudioState audioState,
  ) async {
    if (_isUploadingMedia) return;
    final path = audioState.localFilePath;
    if (path == null || path.isEmpty) return;
    setState(() => _isUploadingMedia = true);
    try {
      final duration = audioState.recordingElapsedSeconds < 1
          ? 1
          : audioState.recordingElapsedSeconds;
      final uploaded =
          await ref.read(mediaUploadServiceProvider).uploadWhisperAudio(
                audioFile: File(path),
                mask: audioState.selectedMask,
                durationSeconds: duration,
              );
      final error = await ref.read(messagesProvider.notifier).sendMessage(
            conversation.id,
            '',
            replyToMessageId: _replyingTo?.id,
            audioMediaId: uploaded.mediaId,
            fallbackAudioUrl: uploaded.audioUrl,
            fallbackDurationLabel: uploaded.durationLabel,
          );
      if (!mounted) return;
      if (sheetContext.mounted) {
        Navigator.of(sheetContext).pop();
      }
      ref.read(audioProvider.notifier).resetRecording();
      if (error != null) {
        showStitchToast(context, error, icon: Icons.error_outline);
      } else if (_replyingTo != null) {
        setState(() => _replyingTo = null);
      }
    } on ApiException catch (error) {
      if (mounted) {
        showStitchToast(context, error.message, icon: Icons.error_outline);
      }
    } catch (_) {
      if (mounted) {
        showStitchToast(
          context,
          'Could not send voice note.',
          icon: Icons.error_outline,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUploadingMedia = false);
      }
    }
  }

  Future<void> _openEmojiQuickSheet(ChatConversation conversation) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Send quick reaction',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: <Widget>[
                    for (final emoji in _kQuickPickerEmojis)
                      InkWell(
                        borderRadius: AppRadius.fullAll,
                        onTap: () {
                          Navigator.of(sheetContext).pop();
                          unawaited(_handleSendMessage(conversation, emoji));
                        },
                        child: Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 26),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openForwardSheet(
    ChatConversation sourceConversation,
    ChatMessage message,
  ) async {
    final targets = ref
        .read(messagesProvider)
        .conversations
        .where((c) => c.id != sourceConversation.id)
        .toList(growable: false);
    if (targets.isEmpty) {
      showStitchToast(context, 'No other conversations available to forward');
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  'Forward message to...',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: targets.length,
                  itemBuilder: (context, index) {
                    final target = targets[index];
                    return ListTile(
                      leading: TrashlyAvatar(
                        imageUrl: target.imageUrl,
                        initials: target.initials,
                        emoji: target.emoji,
                        size: 36,
                        backgroundColor: isDark
                            ? AppColors.darkSurfaceElevated
                            : AppColors.lightBlueSoft,
                      ),
                      title: Text(target.handle),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        unawaited(() async {
                          final error = await ref
                              .read(messagesProvider.notifier)
                              .forwardMessage(
                                chatId: sourceConversation.id,
                                messageId: message.id,
                                targetChatId: target.id,
                              );
                          if (!mounted) return;
                          showStitchToast(
                            this.context,
                            error ?? 'Forwarded to ${target.handle}',
                            icon: error != null
                                ? Icons.error_outline
                                : Icons.forward,
                          );
                        }());
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openReportSheet(
    ChatConversation conversation, {
    String? messageId,
  }) async {
    const reasons = <(String, String)>[
      ('harassment', 'Harassment or abusive behavior'),
      ('doxxing', 'Sharing private identity / doxxing'),
      ('spam', 'Spam or solicitation'),
      ('inappropriate', 'Inappropriate or unsafe content'),
    ];
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkCardSurface : AppColors.lightSurface;

    await showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      backgroundColor: bg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.sm,
                ),
                child: Text(
                  messageId != null ? 'Report message' : 'Report conversation',
                  style: Theme.of(sheetContext).textTheme.titleMedium,
                ),
              ),
              for (final (code, label) in reasons)
                ListTile(
                  leading: const Icon(Icons.flag_outlined),
                  title: Text(label),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(() async {
                      final error = await ref
                          .read(messagesProvider.notifier)
                          .reportChatOrMessage(
                            conversation.id,
                            messageId: messageId,
                            reason: code,
                          );
                      if (!mounted) return;
                      showStitchToast(
                        context,
                        error ??
                            (messageId != null
                                ? 'Message reported to moderation'
                                : 'Conversation reported to moderation'),
                        icon: error != null
                            ? Icons.error_outline
                            : Icons.flag_outlined,
                      );
                    }());
                  },
                ),
              const SizedBox(height: AppSpacing.sm),
            ],
          ),
        );
      },
    );
  }

  Future<void> _openReactionMenu(
    BuildContext context,
    ChatConversation conversation,
    ChatMessage message,
  ) async {
    unawaited(HapticFeedback.mediumImpact());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceBg = isDark ? AppColors.darkCardSurface : AppColors.lightSurface;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final subtleBg =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle;

    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss reaction menu',
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.55 : 0.20),
      transitionDuration: const Duration(milliseconds: 160),
      pageBuilder: (dialogContext, _, _) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
          child: SafeArea(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Navigator.of(dialogContext).pop(),
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                    vertical: AppSpacing.xl,
                  ),
                  child: GestureDetector(
                    onTap: () {},
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 340),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: message.isOutbound
                            ? CrossAxisAlignment.end
                            : CrossAxisAlignment.start,
                        children: <Widget>[
                          // Floating Emoji Reaction Pill
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: AppRadius.fullAll,
                              border: Border.all(color: borderColor, width: 1),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x24000000),
                                  blurRadius: 20,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                for (var i = 0;
                                    i < _kReactionEmojis.length;
                                    i++) ...<Widget>[
                                  _ReactionEmojiButton(
                                    emoji: _kReactionEmojis[i],
                                    isSelected: message.myReaction ==
                                        _kReactionEmojis[i],
                                    isDark: isDark,
                                    onTap: () {
                                      final chosenEmoji = _kReactionEmojis[i];
                                      Navigator.of(dialogContext).pop();
                                      unawaited(() async {
                                        final error = await ref
                                            .read(messagesProvider.notifier)
                                            .toggleReaction(
                                              chatId: conversation.id,
                                              messageId: message.id,
                                              emoji: chosenEmoji,
                                            );
                                        if (!mounted) return;
                                        if (error != null) {
                                          showStitchToast(
                                            this.context,
                                            error,
                                            icon: Icons.error_outline,
                                          );
                                        }
                                      }());
                                    },
                                  ),
                                  const SizedBox(width: 2),
                                ],
                                Material(
                                  color: subtleBg,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.of(dialogContext).pop();
                                      unawaited(() async {
                                        final error = await ref
                                            .read(messagesProvider.notifier)
                                            .toggleReaction(
                                              chatId: conversation.id,
                                              messageId: message.id,
                                              emoji: '🔥',
                                            );
                                        if (!mounted) return;
                                        if (error != null) {
                                          showStitchToast(
                                            this.context,
                                            error,
                                            icon: Icons.error_outline,
                                          );
                                        }
                                      }());
                                    },
                                    customBorder: const CircleBorder(),
                                    child: SizedBox(
                                      width: 34,
                                      height: 34,
                                      child: Icon(
                                        Icons.add,
                                        size: 18,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          // Highlighted Focused Message Bubble
                          IgnorePointer(
                            child: ChatBubble(
                              message: message,
                              avatarImageUrl: conversation.imageUrl,
                              avatarInitials: conversation.initials,
                              avatarEmoji: conversation.emoji,
                              showPeerAvatar: !message.isOutbound,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          // Context Action Sheet (Reply / Forward / Copy / Report)
                          Container(
                            width: 224,
                            decoration: BoxDecoration(
                              color: surfaceBg,
                              borderRadius: AppRadius.inputAll,
                              border: Border.all(color: borderColor, width: 1),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x24000000),
                                  blurRadius: 20,
                                  offset: Offset(0, 8),
                                ),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _ContextMenuRow(
                                  label: 'Reply',
                                  icon: Icons.reply,
                                  textColor: inkColor,
                                  iconColor: mutedColor,
                                  onTap: () {
                                    Navigator.of(dialogContext).pop();
                                    setState(() => _replyingTo = message);
                                  },
                                ),
                                Divider(height: 1, color: borderColor),
                                _ContextMenuRow(
                                  label: 'Forward',
                                  icon: Icons.forward,
                                  textColor: inkColor,
                                  iconColor: mutedColor,
                                  onTap: () {
                                    Navigator.of(dialogContext).pop();
                                    unawaited(
                                      _openForwardSheet(conversation, message),
                                    );
                                  },
                                ),
                                Divider(height: 1, color: borderColor),
                                _ContextMenuRow(
                                  label: 'Copy',
                                  icon: Icons.content_copy,
                                  textColor: inkColor,
                                  iconColor: mutedColor,
                                  onTap: () {
                                    unawaited(
                                      Clipboard.setData(
                                        ClipboardData(text: message.text),
                                      ),
                                    );
                                    Navigator.of(dialogContext).pop();
                                    showStitchToast(
                                      context,
                                      'Copied to clipboard',
                                    );
                                  },
                                ),
                                Divider(height: 1, color: borderColor),
                                _ContextMenuRow(
                                  label: 'Report',
                                  icon: Icons.flag_outlined,
                                  textColor: isDark
                                      ? AppColors.darkRedText
                                      : AppColors.lightDanger,
                                  iconColor: isDark
                                      ? AppColors.darkRedText
                                      : AppColors.lightDanger,
                                  onTap: () {
                                    Navigator.of(dialogContext).pop();
                                    unawaited(
                                      _openReportSheet(
                                        conversation,
                                        messageId: message.id,
                                      ),
                                    );
                                  },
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
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.trashlyColors;
    final canvasColor = isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final typingAccent =
        isDark ? const Color(0xFFFB7185) : AppColors.lightBlueAccent;
    final onlineColor = isDark ? AppColors.darkEmerald : AppColors.lightGreen;

    final conversation = ref.watch(
      messagesProvider.select((state) => state.conversationById(widget.chatId)),
    );
    final isLoading = ref.watch(
      messagesProvider.select((state) => state.isLoading),
    );
    final isPeerTyping = ref.watch(
      messagesProvider.select((state) => state.isPeerTyping(widget.chatId)),
    );

    if (conversation == null && isLoading) {
      return Scaffold(
        backgroundColor: canvasColor,
        body: const TrashlyChatSkeleton(),
      );
    }

    if (conversation == null) {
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
                  color: canvasColor,
                  border: Border(
                    bottom: BorderSide(color: borderColor, width: 1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    TrashlyIconButton(
                      icon: Icons.arrow_back_ios_new,
                      semanticLabel: 'Back to messages',
                      iconSize: 20,
                      iconColor: inkColor,
                      onPressed: () => _handleBack(context),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Expanded(
                      child: Text(
                        'Conversation',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: inkColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.screenMargin),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 420),
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.xl),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkCardSurface
                              : AppColors.lightSurface,
                          borderRadius: AppRadius.cardAll,
                          border: Border.all(color: borderColor, width: 1),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Text(
                              'Conversation unavailable',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'This conversation may have been deleted or closed.',
                              style: TextStyle(
                                fontSize: 14,
                                color: mutedColor,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            TrashlyButton(
                              label: 'Back to Messages',
                              isExpanded: true,
                              onPressed: () => _handleBack(context),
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
        ),
      );
    }

    final revealedIdentity = conversation.visibleRealIdentity;
    final visibleMessages = _searchQuery.isEmpty
        ? conversation.messages
        : conversation.messages
            .where((m) => m.text.toLowerCase().contains(_searchQuery))
            .toList(growable: false);

    // Find index of the last outbound message for the 'Seen' receipt.
    var lastOutboundIndex = -1;
    for (var i = visibleMessages.length - 1; i >= 0; i--) {
      if (visibleMessages[i].isOutbound) {
        lastOutboundIndex = i;
        break;
      }
    }

    return Scaffold(
      backgroundColor: canvasColor,
      resizeToAvoidBottomInset: true,
      body: Column(
        children: <Widget>[
          // Sticky Stitch Header
          Container(
            decoration: BoxDecoration(
              color: canvasColor.withValues(alpha: 0.95),
              border: Border(
                bottom: BorderSide(color: borderColor, width: 1),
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
                        key: const ValueKey<String>('chat_back_button'),
                        icon: Icons.arrow_back_ios_new,
                        semanticLabel: 'Back to messages',
                        iconSize: 20,
                        iconColor: inkColor,
                        onPressed: () => _handleBack(context),
                      ),
                      // Avatar + Online Green Dot
                      SizedBox(
                        width: 36,
                        height: 36,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: <Widget>[
                            TrashlyAvatar(
                              imageUrl: conversation.imageUrl,
                              initials: conversation.initials,
                              emoji: conversation.emoji,
                              size: 36,
                              backgroundColor: isDark
                                  ? AppColors.darkSurfaceElevated
                                  : AppColors.lightBlueSoft,
                              borderColor: borderColor,
                              semanticLabel: '${conversation.handle} avatar',
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: onlineColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: canvasColor,
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      // Handle + Active now / Typing... / Revealed identity
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              conversation.handle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: inkColor,
                              ),
                            ),
                            Text(
                              isPeerTyping
                                  ? 'Typing...'
                                  : (revealedIdentity ?? 'Active now'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isPeerTyping
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: isPeerTyping
                                    ? typingAccent
                                    : (revealedIdentity != null
                                        ? colors.accentBlue
                                        : mutedColor),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Call, Videocam, More Options
                      TrashlyIconButton(
                        icon: Icons.call,
                        semanticLabel: 'Voice call',
                        iconSize: 21,
                        visualSize: 38,
                        iconColor: inkColor,
                        onPressed: _openVoiceCallComingSoon,
                      ),
                      TrashlyIconButton(
                        icon: Icons.videocam,
                        semanticLabel: 'Video call',
                        iconSize: 22,
                        visualSize: 38,
                        iconColor: inkColor,
                        onPressed: _openVideoCallComingSoon,
                      ),
                      PopupMenuButton<String>(
                        tooltip: 'More options',
                        color: isDark
                            ? AppColors.darkCardSurface
                            : AppColors.lightSurface,
                        shape: RoundedRectangleBorder(
                          borderRadius: AppRadius.inputAll,
                          side: BorderSide(color: borderColor, width: 1),
                        ),
                        onSelected: (value) {
                          switch (value) {
                            case 'mute':
                              final wasMuted = conversation.isMuted;
                              unawaited(() async {
                                final error = await ref
                                    .read(messagesProvider.notifier)
                                    .toggleMute(conversation.id);
                                if (!context.mounted) return;
                                showStitchToast(
                                  context,
                                  error ??
                                      (wasMuted
                                          ? 'Notifications unmuted'
                                          : 'Notifications muted'),
                                );
                              }());
                            case 'search':
                              setState(() {
                                _isSearchActive = !_isSearchActive;
                                if (!_isSearchActive) {
                                  _searchController.clear();
                                }
                              });
                            case 'reveal':
                              unawaited(
                                showMutualRevealSheet(
                                  context,
                                  chatId: conversation.id,
                                ),
                              );
                            case 'report':
                              unawaited(_openReportSheet(conversation));
                            case 'leave':
                              unawaited(() async {
                                final error = await ref
                                    .read(messagesProvider.notifier)
                                    .leaveConversation(conversation.id);
                                if (!context.mounted) return;
                                if (error != null) {
                                  showStitchToast(
                                    context,
                                    error,
                                    icon: Icons.error_outline,
                                  );
                                  return;
                                }
                                _handleBack(context);
                              }());
                          }
                        },
                        itemBuilder: (context) => <PopupMenuEntry<String>>[
                          PopupMenuItem<String>(
                            value: 'mute',
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  conversation.isMuted
                                      ? Icons.notifications_active_outlined
                                      : Icons.notifications_off_outlined,
                                  size: 18,
                                  color: mutedColor,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    conversation.isMuted
                                        ? 'Unmute messages'
                                        : 'Mute messages',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: inkColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'search',
                            child: Row(
                              children: <Widget>[
                                Icon(Icons.search, size: 18, color: mutedColor),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    'Search chat',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: inkColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'reveal',
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.key_outlined,
                                  size: 18,
                                  color: colors.accentBlue,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    'Mutual Reveal',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: inkColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'report',
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.flag_outlined,
                                  size: 18,
                                  color: isDark
                                      ? AppColors.darkRedText
                                      : AppColors.lightDanger,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    'Report',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: isDark
                                          ? AppColors.darkRedText
                                          : AppColors.lightDanger,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          PopupMenuItem<String>(
                            value: 'leave',
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.exit_to_app,
                                  size: 18,
                                  color: mutedColor,
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Flexible(
                                  child: Text(
                                    'Leave chat',
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(color: inkColor),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minWidth: AppSpacing.minTouchTarget,
                            minHeight: AppSpacing.minTouchTarget,
                          ),
                          child: Center(
                            widthFactor: 1.0,
                            heightFactor: 1.0,
                            child: Icon(
                              Icons.more_horiz,
                              size: 22,
                              color: inkColor,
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
          // Inline Search Chat Bar (when toggled from more_horiz menu)
          if (_isSearchActive)
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkCardSurface
                    : AppColors.lightSurfaceRecessed,
                border: Border(
                  bottom: BorderSide(color: borderColor, width: 1),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Icon(Icons.search, size: 18, color: mutedColor),
                  const SizedBox(width: AppSpacing.xs),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: TextStyle(fontSize: 14, color: inkColor),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Search in conversation...',
                        hintStyle: TextStyle(fontSize: 14, color: mutedColor),
                      ),
                    ),
                  ),
                  TrashlyIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Close search',
                    iconSize: 18,
                    visualSize: 32,
                    iconColor: mutedColor,
                    onPressed: () {
                      setState(() {
                        _isSearchActive = false;
                        _searchController.clear();
                      });
                    },
                  ),
                ],
              ),
            ),
          // Reveal Status Strip (when reveal requested or mutually revealed)
          if (conversation.revealStatus != MutualRevealStatus.anonymous)
            _RevealStatusStrip(
              conversation: conversation,
              isDark: isDark,
              onTap: () => unawaited(
                showMutualRevealSheet(context, chatId: conversation.id),
              ),
            ),
          // Chat Thread
          Expanded(
            child: CustomScrollView(
              slivers: <Widget>[
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    AppSpacing.md,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate(<Widget>[
                      // Timestamp Divider & Pagination
                      if (conversation.nextMessagesCursor != null &&
                          conversation.nextMessagesCursor!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                          child: Center(
                            child: TextButton(
                              onPressed: _isLoadingOlder
                                  ? null
                                  : () {
                                      setState(() => _isLoadingOlder = true);
                                      unawaited(
                                        ref
                                            .read(messagesProvider.notifier)
                                            .loadMoreMessages(conversation.id)
                                            .whenComplete(() {
                                          if (mounted) {
                                            setState(
                                              () => _isLoadingOlder = false,
                                            );
                                          }
                                        }),
                                      );
                                    },
                              child: Text(
                                _isLoadingOlder
                                    ? 'Loading...'
                                    : 'Load earlier messages',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: colors.accentBlue,
                                ),
                              ),
                            ),
                          ),
                        ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Center(
                          child: Text(
                            'Today, ${visibleMessages.isNotEmpty ? visibleMessages.first.timestampLabel : '9:14 PM'}',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                              color: mutedColor,
                            ),
                          ),
                        ),
                      ),
                      for (var i = 0; i < visibleMessages.length; i++) ...<Widget>[
                        Builder(
                          builder: (context) {
                            final msg = visibleMessages[i];
                            final prev = i > 0 ? visibleMessages[i - 1] : null;
                            final next = i < visibleMessages.length - 1
                                ? visibleMessages[i + 1]
                                : null;
                            final isFirstInGroup =
                                prev == null || prev.isOutbound != msg.isOutbound;
                            final isLastInGroup =
                                next == null || next.isOutbound != msg.isOutbound;
                            final showSeen = i == lastOutboundIndex &&
                                conversation.isReadReceiptShown;

                            return Padding(
                              padding: EdgeInsets.only(
                                bottom: isLastInGroup ? AppSpacing.sm : 4,
                              ),
                              child: ChatBubble(
                                key: ValueKey<String>(msg.id),
                                message: msg,
                                avatarImageUrl: conversation.imageUrl,
                                avatarInitials: conversation.initials,
                                avatarEmoji: conversation.emoji,
                                showPeerAvatar:
                                    !msg.isOutbound && isLastInGroup,
                                isFirstInGroup: isFirstInGroup,
                                isLastInGroup: isLastInGroup,
                                reactionEmoji: msg.primaryReactionEmoji,
                                showSeenReceipt: showSeen,
                                isAudioPlaying:
                                    _playingAudioMessageId == msg.id,
                                audioProgress: _playingAudioMessageId == msg.id
                                    ? _audioProgress
                                    : 0.0,
                                onToggleAudio: msg.hasAudio
                                    ? () => unawaited(_toggleMessageAudio(msg))
                                    : null,
                                onLongPress: () => unawaited(
                                  _openReactionMenu(
                                    context,
                                    conversation,
                                    msg,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                      if (isPeerTyping)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: _TypingIndicatorBubble(
                            conversation: conversation,
                            isDark: isDark,
                          ),
                        ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
          // Bottom Composer Dock
          ChatComposerBar(
            hintText: 'Message...',
            replyPreviewText: _replyingTo?.text,
            replyPreviewSender: _replyingTo?.senderLabel,
            onCancelReply: () => setState(() => _replyingTo = null),
            onChanged: (text) {
              if (text.trim().isEmpty) {
                ref.read(realtimeServiceProvider).stopTyping(conversation.id);
              } else {
                ref.read(realtimeServiceProvider).notifyTyping(conversation.id);
              }
            },
            onCameraTap: () => unawaited(
              _pickAndSendImage(conversation, ImageSource.camera),
            ),
            onMicTap: () => unawaited(_openVoiceNoteSheet(conversation)),
            onGalleryTap: () => unawaited(
              _pickAndSendImage(conversation, ImageSource.gallery),
            ),
            onEmojiTap: () => unawaited(_openEmojiQuickSheet(conversation)),
            onSend: (text) => unawaited(_handleSendMessage(conversation, text)),
          ),
        ],
      ),
    );
  }
}

class _RevealStatusStrip extends StatelessWidget {
  const _RevealStatusStrip({
    required this.conversation,
    required this.isDark,
    required this.onTap,
  });

  final ChatConversation conversation;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final revealedIdentity = conversation.visibleRealIdentity;
    final bg = isDark
        ? AppColors.darkCardSurface
        : AppColors.lightSurfaceRecessed;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final accent =
        isDark ? const Color(0xFFFB7185) : AppColors.lightBlueAccent;

    final String label = switch (conversation.revealStatus) {
      MutualRevealStatus.mutuallyRevealed => revealedIdentity == null
          ? 'Identity Revealed'
          : 'Identity Revealed: $revealedIdentity',
      MutualRevealStatus.selfRequested =>
        'Mutual reveal request sent · Waiting for ${conversation.handle}',
      MutualRevealStatus.peerRequested =>
        '${conversation.handle} requested a mutual reveal · Tap to respond',
      MutualRevealStatus.anonymous => '',
    };

    return Material(
      color: bg,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: 8,
          ),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: borderColor, width: 1),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(Icons.verified_user_outlined, size: 15, color: accent),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypingIndicatorBubble extends StatefulWidget {
  const _TypingIndicatorBubble({
    required this.conversation,
    required this.isDark,
  });

  final ChatConversation conversation;
  final bool isDark;

  @override
  State<_TypingIndicatorBubble> createState() => _TypingIndicatorBubbleState();
}

class _TypingIndicatorBubbleState extends State<_TypingIndicatorBubble>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    if (!_isFlutterTest) {
      _controller = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1200),
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bubbleBg = widget.isDark
        ? AppColors.darkSurfaceElevated
        : AppColors.lightSurfaceSubtle;
    final borderColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final dotColor =
        widget.isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;

    return Semantics(
      label: '${widget.conversation.handle} is typing',
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.xs, bottom: 2),
            child: TrashlyAvatar(
              imageUrl: widget.conversation.imageUrl,
              initials: widget.conversation.initials,
              emoji: widget.conversation.emoji,
              size: 28,
              backgroundColor: bubbleBg,
              borderColor: borderColor,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: bubbleBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List<Widget>.generate(3, (index) {
                if (_controller == null) {
                  return Padding(
                    padding: EdgeInsets.only(right: index < 2 ? 6 : 0),
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: dotColor.withValues(alpha: 0.7),
                        shape: BoxShape.circle,
                      ),
                    ),
                  );
                }
                return AnimatedBuilder(
                  animation: _controller!,
                  builder: (context, _) {
                    final phase = (_controller!.value - index * 0.16) % 1.0;
                    final wave =
                        phase < 0.5 ? (1.0 - (phase - 0.25).abs() * 4) : 0.0;
                    final dy = -4.0 * wave.clamp(0.0, 1.0);
                    final alpha = 0.45 + 0.55 * wave.clamp(0.0, 1.0);
                    return Padding(
                      padding: EdgeInsets.only(right: index < 2 ? 6 : 0),
                      child: Transform.translate(
                        offset: Offset(0, dy),
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: dotColor.withValues(alpha: alpha),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    );
                  },
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReactionEmojiButton extends StatelessWidget {
  const _ReactionEmojiButton({
    required this.emoji,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  final String emoji;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selectedBg = isDark
        ? AppColors.darkRose.withValues(alpha: 0.18)
        : AppColors.lightBlueSoft;

    return Material(
      color: isSelected ? selectedBg : Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: Text(
              emoji,
              style: const TextStyle(fontSize: 20, height: 1.0),
            ),
          ),
        ),
      ),
    );
  }
}

class _ContextMenuRow extends StatelessWidget {
  const _ContextMenuRow({
    required this.label,
    required this.icon,
    required this.textColor,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color textColor;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 11,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: textColor,
                  ),
                ),
                Icon(icon, size: 18, color: iconColor),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
