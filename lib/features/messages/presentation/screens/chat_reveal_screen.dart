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
import '../../../../core/widgets/trashly_action_sheet.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_gender_tag.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_media_editor.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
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

class _ChatRevealScreenState extends ConsumerState<ChatRevealScreen>
    with WidgetsBindingObserver, TickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _composerFocusNode = FocusNode();
  late final AnimationController _timelineController;
  final Map<String, GlobalKey> _messageKeys = <String, GlobalKey>{};
  String? _highlightedMessageId;
  bool _isSearchActive = false;
  String _searchQuery = '';
  bool _showScrollToBottom = false;
  String? _lastNewestMessageId;
  bool _wasPeerTyping = false;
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
    WidgetsBinding.instance.addObserver(this);
    _timelineController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _sessionNotifier = ref.read(sessionProvider.notifier);
    _realtimeService = ref.read(realtimeServiceProvider);
    _scheduleEnterChat();
    _searchController.addListener(_onSearchChanged);
    _scrollController.addListener(_handleScroll);
  }

  void _handleScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final isScrolledUp = position.pixels > 140;
    if (isScrolledUp != _showScrollToBottom && mounted) {
      setState(() => _showScrollToBottom = isScrolledUp);
    }
  }

  void _scrollToBottom({bool animated = true}) {
    if (!_scrollController.hasClients) return;
    const target = 0.0;
    if (!animated || _isFlutterTest) {
      if (_scrollController.position.pixels.abs() > 0.5) {
        _scrollController.jumpTo(target);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        if (_scrollController.position.pixels.abs() > 2.0) {
          _scrollController.jumpTo(target);
        }
      });
    } else {
      unawaited(
        _scrollController
            .animateTo(
              target,
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
            )
            .then((_) {
          if (!mounted || !_scrollController.hasClients) return;
          if (_scrollController.position.pixels > 4.0) {
            unawaited(
              _scrollController.animateTo(
                target,
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOut,
              ),
            );
          }
        }),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      unawaited(
        ref
            .read(messagesProvider.notifier)
            .loadConversationDetail(widget.chatId, markRead: true),
      );
    }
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
        _showScrollToBottom = false;
        _isLoadingOlder = false;
        _lastNewestMessageId = null;
        _wasPeerTyping = false;
        _searchController.clear();
      });
      _scheduleEnterChat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.removeListener(_handleScroll);
    _scrollController.dispose();
    _timelineController.dispose();
    _composerFocusNode.dispose();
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
      final notifier = ref.read(messagesProvider.notifier);
      notifier.clearLocalUnread(targetChatId);
      unawaited(notifier.loadConversationDetail(targetChatId, markRead: true));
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

  String _replyPreviewTextFor(ChatMessage message) {
    final trimmed = message.text.trim();
    if (trimmed.isNotEmpty) return trimmed;
    if (message.hasAudio) {
      return 'Voice note (${message.audioDurationLabel ?? '0:05'})';
    }
    if (message.mediaUrl != null && message.mediaUrl!.trim().isNotEmpty) {
      return 'Photo';
    }
    return 'Message';
  }

  String _replySenderFor(ChatMessage message, ChatConversation conversation) {
    return message.isOutbound ? 'yourself' : conversation.handle;
  }

  void _beginReplyTo(ChatMessage message) {
    setState(() {
      _replyingTo = message;
    });
    _composerFocusNode.requestFocus();
  }

  void _handleTimelineDragUpdate(double dx) {
    final next = (_timelineController.value - dx / 92.0).clamp(0.0, 1.0);
    _timelineController.value = next;
  }

  void _handleTimelineDragEnd(double velocity) {
    if (_timelineController.value == 0.0) return;
    unawaited(
      _timelineController.animateTo(
        0.0,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  void _scrollToMessage(String messageId) {
    final targetContext = _messageKeys[messageId]?.currentContext;
    if (targetContext != null) {
      unawaited(
        Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          alignment: 0.45,
        ),
      );
    }
    setState(() => _highlightedMessageId = messageId);
    unawaited(
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (mounted && _highlightedMessageId == messageId) {
          setState(() => _highlightedMessageId = null);
        }
      }),
    );
  }

  Future<void> _handleSendMessage(
    ChatConversation conversation,
    String rawText,
  ) async {
    final replyingTo = _replyingTo;
    final replyToId = replyingTo?.id;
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
          fallbackReplyPreviewText:
              replyingTo != null ? _replyPreviewTextFor(replyingTo) : null,
          fallbackReplySenderLabel:
              replyingTo != null ? _replySenderFor(replyingTo, conversation) : null,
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
      final replyingTo = _replyingTo;
      final error = await ref.read(messagesProvider.notifier).sendMessage(
            conversation.id,
            '',
            replyToMessageId: replyingTo?.id,
            fallbackReplyPreviewText:
                replyingTo != null ? _replyPreviewTextFor(replyingTo) : null,
            fallbackReplySenderLabel: replyingTo != null
                ? _replySenderFor(replyingTo, conversation)
                : null,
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
      final replyingTo = _replyingTo;
      final error = await ref.read(messagesProvider.notifier).sendMessage(
            conversation.id,
            '',
            replyToMessageId: replyingTo?.id,
            fallbackReplyPreviewText:
                replyingTo != null ? _replyPreviewTextFor(replyingTo) : null,
            fallbackReplySenderLabel: replyingTo != null
                ? _replySenderFor(replyingTo, conversation)
                : null,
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
    await showTrashlySheet<void>(
      context: context,
      title: 'Send quick reaction',
      subtitle: 'Tap an emoji to send right away',
      builder: (sheetContext) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: TrashlyMenuSurface.groupBackground(sheetContext),
                borderRadius: const BorderRadius.all(Radius.circular(18)),
                border: Border.all(
                  color: TrashlyMenuSurface.groupBorder(sheetContext),
                  width: 1,
                ),
              ),
              child: Wrap(
                alignment: WrapAlignment.spaceEvenly,
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: <Widget>[
                  for (final emoji in _kQuickPickerEmojis)
                    Material(
                      color: Colors.transparent,
                      borderRadius: AppRadius.fullAll,
                      child: InkWell(
                        borderRadius: AppRadius.fullAll,
                        onTap: () {
                          unawaited(HapticFeedback.selectionClick());
                          Navigator.of(sheetContext).pop();
                          unawaited(_handleSendMessage(conversation, emoji));
                        },
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: Text(
                              emoji,
                              style: const TextStyle(fontSize: 26),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            TrashlySheetCancelButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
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
    await showTrashlySheet<void>(
      context: context,
      title: 'Forward message to...',
      subtitle: 'Pick a conversation to share this message',
      builder: (sheetContext) {
        final colors = sheetContext.trashlyColors;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Material(
              color: TrashlyMenuSurface.groupBackground(sheetContext),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: const BorderRadius.all(Radius.circular(18)),
                side: BorderSide(
                  color: TrashlyMenuSurface.groupBorder(sheetContext),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: targets.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  thickness: 0.75,
                  indent: 64,
                  endIndent: 14,
                  color: TrashlyMenuSurface.divider(sheetContext),
                ),
                itemBuilder: (context, index) {
                  final target = targets[index];
                  return InkWell(
                    onTap: () {
                      unawaited(HapticFeedback.selectionClick());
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
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: 8,
                        ),
                        child: Row(
                          children: <Widget>[
                            TrashlyAvatar(
                              imageUrl: target.imageUrl,
                              initials: target.initials,
                              emoji: target.emoji,
                              size: 38,
                              backgroundColor: isDark
                                  ? AppColors.darkSurfaceElevated
                                  : AppColors.lightBlueSoft,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Text(
                                    target.handle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: colors.inkPrimary,
                                    ),
                                  ),
                                  if (target.hasGenderLabel)
                                    Text(
                                      target.formattedGender,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: colors.inkMuted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.send_rounded,
                              size: 16,
                              color: colors.inkGhost,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            TrashlySheetCancelButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openReportSheet(
    ChatConversation conversation, {
    String? messageId,
  }) async {
    const reasons = <(String, String, String, IconData)>[
      (
        'harassment',
        'Harassment or abusive behavior',
        'Targeted abuse, threats, or bullying',
        Icons.gpp_maybe_outlined,
      ),
      (
        'doxxing',
        'Sharing private identity / doxxing',
        'Leaking names, numbers, or roll IDs',
        Icons.visibility_off_outlined,
      ),
      (
        'spam',
        'Spam or solicitation',
        'Scams, repetition, or promo links',
        Icons.report_gmailerrorred_outlined,
      ),
      (
        'inappropriate',
        'Inappropriate or unsafe content',
        'Violates campus safety guidelines',
        Icons.flag_outlined,
      ),
    ];

    await showTrashlySheet<void>(
      context: context,
      title: messageId != null ? 'Report message' : 'Report conversation',
      subtitle: 'Choose a reason for moderation review',
      builder: (sheetContext) {
        return TrashlyActionSheetContent(
          actions: <TrashlyActionItem>[
            for (final (code, label, subtitle, icon) in reasons)
              TrashlyActionItem(
                icon: icon,
                label: label,
                subtitle: subtitle,
                tone: TrashlyActionTone.destructive,
                showChevron: true,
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
          ],
        );
      },
    );
  }

  Future<void> _openChatOptionsSheet(ChatConversation conversation) async {
    await showTrashlyActionSheet<void>(
      context: context,
      title: 'Chat Options',
      subtitle: conversation.handle,
      actions: <TrashlyActionItem>[
        TrashlyActionItem(
          icon: conversation.isMuted
              ? Icons.notifications_active_outlined
              : Icons.notifications_off_outlined,
          label: conversation.isMuted ? 'Unmute messages' : 'Mute messages',
          subtitle: conversation.isMuted
              ? 'Resume notifications for this chat'
              : 'Silence message alerts here',
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            final wasMuted = conversation.isMuted;
            unawaited(() async {
              final error = await ref
                  .read(messagesProvider.notifier)
                  .toggleMute(conversation.id);
              if (!mounted) return;
              showStitchToast(
                context,
                error ??
                    (wasMuted
                        ? 'Notifications unmuted'
                        : 'Notifications muted'),
              );
            }());
          },
        ),
        TrashlyActionItem(
          icon: Icons.search_rounded,
          label: 'Search chat',
          subtitle: 'Find text inside this conversation',
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            setState(() {
              _isSearchActive = !_isSearchActive;
              if (!_isSearchActive) {
                _searchController.clear();
              }
            });
          },
        ),
        TrashlyActionItem(
          icon: Icons.key_outlined,
          label: 'Mutual Reveal',
          subtitle: 'Request double-blind identity reveal',
          tone: TrashlyActionTone.brand,
          showChevron: true,
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            unawaited(
              showMutualRevealSheet(
                context,
                chatId: conversation.id,
              ),
            );
          },
        ),
      ],
      destructiveActions: <TrashlyActionItem>[
        TrashlyActionItem(
          icon: Icons.flag_outlined,
          label: 'Report',
          subtitle: 'Report this conversation to moderation',
          tone: TrashlyActionTone.destructive,
          showChevron: true,
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            unawaited(_openReportSheet(conversation));
          },
        ),
        TrashlyActionItem(
          icon: Icons.exit_to_app_rounded,
          label: 'Leave chat',
          subtitle: 'End and remove this conversation',
          tone: TrashlyActionTone.destructive,
          onTap: () {
            Navigator.of(context, rootNavigator: true).pop();
            unawaited(() async {
              final error = await ref
                  .read(messagesProvider.notifier)
                  .leaveConversation(conversation.id);
              if (!mounted) return;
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
          },
        ),
      ],
    );
  }

  Future<void> _openReactionMenu(
    BuildContext context,
    ChatConversation conversation,
    ChatMessage message,
  ) async {
    unawaited(HapticFeedback.mediumImpact());
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final subtleBg =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle;

    await showGeneralDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: true,
      barrierLabel: 'Dismiss reaction menu',
      barrierColor: Colors.black.withValues(alpha: isDark ? 0.62 : 0.28),
      transitionDuration: const Duration(milliseconds: 200),
      transitionBuilder: (dialogContext, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.90, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
      pageBuilder: (dialogContext, _, _) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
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
                              color: TrashlyMenuSurface.background(dialogContext)
                                  .withValues(alpha: 0.96),
                              borderRadius: AppRadius.fullAll,
                              border: Border.all(
                                color: TrashlyMenuSurface.outerBorder(
                                  dialogContext,
                                ),
                                width: 1,
                              ),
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
                          // Unified Context Action Group (Reply / Forward / Copy / Report)
                          SizedBox(
                            width: 248,
                            child: TrashlyActionGroup(
                              items: <TrashlyActionItem>[
                                TrashlyActionItem(
                                  icon: Icons.reply_rounded,
                                  label: 'Reply',
                                  onTap: () {
                                    Navigator.of(dialogContext).pop();
                                    _beginReplyTo(message);
                                  },
                                ),
                                TrashlyActionItem(
                                  icon: Icons.forward_rounded,
                                  label: 'Forward',
                                  onTap: () {
                                    Navigator.of(dialogContext).pop();
                                    unawaited(
                                      _openForwardSheet(conversation, message),
                                    );
                                  },
                                ),
                                TrashlyActionItem(
                                  icon: Icons.content_copy_rounded,
                                  label: 'Copy',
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
                                TrashlyActionItem(
                                  icon: Icons.flag_outlined,
                                  label: 'Report',
                                  tone: TrashlyActionTone.destructive,
                                  showChevron: true,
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
    final brandCrimson =
        isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose;
    final canvasColor = isDark ? AppColors.darkCanvas : AppColors.lightCanvas;
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.08)
        : AppColors.lightBorder;
    final inkColor = isDark ? Colors.white : AppColors.lightInkPrimary;
    final mutedColor = isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;
    final typingAccent = brandCrimson;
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
    final newestMessageId =
        conversation.messages.isNotEmpty ? conversation.messages.first.id : '';
    if (_lastNewestMessageId == null) {
      _lastNewestMessageId = newestMessageId;
    } else if (newestMessageId.isNotEmpty &&
        newestMessageId != _lastNewestMessageId) {
      final isNewestOutbound = conversation.messages.first.isOutbound;
      _lastNewestMessageId = newestMessageId;
      if (!_showScrollToBottom || isNewestOutbound) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToBottom();
        });
      }
    }
    if (isPeerTyping && !_wasPeerTyping) {
      _wasPeerTyping = true;
      if (!_showScrollToBottom) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _scrollToBottom();
        });
      }
    } else if (!isPeerTyping && _wasPeerTyping) {
      _wasPeerTyping = false;
    }
    final visibleMessages = conversation.messages
        .where(
          (m) =>
              !m.isSystemNotice &&
              (_searchQuery.isEmpty ||
                  m.text.toLowerCase().contains(_searchQuery)),
        )
        .toList(growable: false);

    // visibleMessages is ordered newest-to-oldest (index 0 = newest at bottom).
    var lastOutboundIndex = -1;
    for (var i = 0; i < visibleMessages.length; i++) {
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
          // Frosted Glass Instagram DM Header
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
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 56),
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
                      // Avatar + Online Green Dot (only when peer is actually online)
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
                            if (conversation.isOnline)
                              Positioned(
                                right: -1,
                                bottom: -1,
                                child: Semantics(
                                  label: 'Active now',
                                  child: TrashlyPulseDot(
                                    color: onlineColor,
                                    size: 10,
                                    ringBorderColor: canvasColor,
                                    ringBorderWidth: 2,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      // Handle + Gender beside handle, with Presence / Typing... / Revealed identity below
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Wrap(
                              spacing: 5,
                              runSpacing: 2,
                              crossAxisAlignment: WrapCrossAlignment.center,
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
                                if (conversation.hasGenderLabel)
                                  TrashlyGenderTag(
                                    label: conversation.genderLabel,
                                    symbol: conversation.genderSymbol,
                                    compact: true,
                                  ),
                              ],
                            ),
                            _ChatHeaderSubtitle(
                              conversation: conversation,
                              isPeerTyping: isPeerTyping,
                              revealedIdentity: revealedIdentity,
                              mutedColor: mutedColor,
                              typingAccent: typingAccent,
                              onlineColor: onlineColor,
                              revealedColor: brandCrimson,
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
                      TrashlyIconButton(
                        icon: Icons.more_horiz,
                        semanticLabel: 'More options',
                        iconSize: 22,
                        visualSize: 38,
                        iconColor: inkColor,
                        onPressed: () =>
                            unawaited(_openChatOptionsSheet(conversation)),
                      ),
                    ],
                  ),
                ),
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
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.25,
                        color: inkColor,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        constraints: const BoxConstraints(),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        hintText: 'Search in conversation...',
                        hintStyle: TextStyle(
                          fontSize: 14,
                          height: 1.25,
                          color: mutedColor,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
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
          // Chat Thread (supports swipe-left anywhere for timeline & swipe-right per bubble for reply)
          Expanded(
            child: Stack(
              children: <Widget>[
                GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onHorizontalDragUpdate: (details) {
                    if (details.delta.dx < -0.8 ||
                        _timelineController.value > 0.0) {
                      _handleTimelineDragUpdate(details.delta.dx);
                    }
                  },
                  onHorizontalDragEnd: (details) =>
                      _handleTimelineDragEnd(details.primaryVelocity ?? 0.0),
                  onHorizontalDragCancel: () => _handleTimelineDragEnd(0.0),
                  child: AnimatedBuilder(
                    animation: _timelineController,
                    builder: (context, _) {
                      final timelineProgress = _timelineController.value;
                      return CustomScrollView(
                        controller: _scrollController,
                        reverse: true,
                        slivers: <Widget>[
                          // Offset 0 (bottom, right above composer): typing indicator & bottom padding.
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              0,
                              AppSpacing.md,
                              AppSpacing.md,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: Curves.easeOutBack,
                                switchOutCurve: Curves.easeInCubic,
                                transitionBuilder: (child, animation) {
                                  return FadeTransition(
                                    opacity: animation,
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.78,
                                        end: 1.0,
                                      ).animate(animation),
                                      alignment: Alignment.bottomLeft,
                                      child: child,
                                    ),
                                  );
                                },
                                child: isPeerTyping
                                    ? Padding(
                                        key: const ValueKey<String>(
                                          'typing_indicator_active',
                                        ),
                                        padding: const EdgeInsets.only(top: 4),
                                        child: _TypingIndicatorBubble(
                                          conversation: conversation,
                                          isDark: isDark,
                                        ),
                                      )
                                    : const SizedBox.shrink(
                                        key: ValueKey<String>(
                                          'typing_indicator_idle',
                                        ),
                                      ),
                              ),
                            ),
                          ),
                          // Messages ordered newest-to-oldest (index 0 at bottom).
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                            sliver: SliverList.builder(
                              itemCount: visibleMessages.length,
                              itemBuilder: (context, i) {
                                final msg = visibleMessages[i];
                                final prevOlder = i < visibleMessages.length - 1
                                    ? visibleMessages[i + 1]
                                    : null;
                                final nextNewer =
                                    i > 0 ? visibleMessages[i - 1] : null;
                                final isFirstInGroup = prevOlder == null ||
                                    prevOlder.isOutbound != msg.isOutbound;
                                final isLastInGroup = nextNewer == null ||
                                    nextNewer.isOutbound != msg.isOutbound;
                                final showSeen = i == lastOutboundIndex &&
                                    conversation.isReadReceiptShown;
                                final itemKey = _messageKeys.putIfAbsent(
                                  msg.id,
                                  () => GlobalKey(),
                                );

                                return Padding(
                                  key: itemKey,
                                  padding: EdgeInsets.only(
                                    bottom: isLastInGroup ? AppSpacing.sm : 3,
                                  ),
                                  child: ChatBubble(
                                    key: ValueKey<String>(msg.id),
                                    message: msg,
                                    peerHandle: conversation.handle,
                                    avatarImageUrl: conversation.imageUrl,
                                    avatarInitials: conversation.initials,
                                    avatarEmoji: conversation.emoji,
                                    showPeerAvatar:
                                        !msg.isOutbound && isLastInGroup,
                                    isFirstInGroup: isFirstInGroup,
                                    isLastInGroup: isLastInGroup,
                                    reactionEmoji: msg.primaryReactionEmoji,
                                    showSeenReceipt: showSeen,
                                    timelineRevealProgress: timelineProgress,
                                    onTimelineDragUpdate:
                                        _handleTimelineDragUpdate,
                                    onTimelineDragEnd: _handleTimelineDragEnd,
                                    onSwipeReply: () => _beginReplyTo(msg),
                                    onDoubleTapHeart: () => unawaited(
                                      ref
                                          .read(messagesProvider.notifier)
                                          .toggleReaction(
                                            chatId: conversation.id,
                                            messageId: msg.id,
                                            emoji: '❤️',
                                          ),
                                    ),
                                    onTapReplyPreview:
                                        msg.replyToMessageId != null
                                            ? () => _scrollToMessage(
                                                  msg.replyToMessageId!,
                                                )
                                            : null,
                                    isHighlighted:
                                        _highlightedMessageId == msg.id,
                                    isAudioPlaying:
                                        _playingAudioMessageId == msg.id,
                                    audioProgress:
                                        _playingAudioMessageId == msg.id
                                            ? _audioProgress
                                            : 0.0,
                                    onToggleAudio: msg.hasAudio
                                        ? () =>
                                            unawaited(_toggleMessageAudio(msg))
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
                          ),
                          // Top header (above oldest loaded message): pagination & date divider.
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.sm,
                              AppSpacing.md,
                              AppSpacing.sm,
                            ),
                            sliver: SliverToBoxAdapter(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  if (conversation.nextMessagesCursor != null &&
                                      conversation
                                          .nextMessagesCursor!.isNotEmpty)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: AppSpacing.xs,
                                      ),
                                      child: Center(
                                        child: TextButton(
                                          onPressed: _isLoadingOlder
                                              ? null
                                              : () {
                                                  setState(
                                                    () => _isLoadingOlder = true,
                                                  );
                                                  unawaited(
                                                    ref
                                                        .read(
                                                          messagesProvider
                                                              .notifier,
                                                        )
                                                        .loadMoreMessages(
                                                          conversation.id,
                                                        )
                                                        .whenComplete(() {
                                                      if (mounted) {
                                                        setState(
                                                          () => _isLoadingOlder =
                                                              false,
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
                                              color: brandCrimson,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  Center(
                                    child: Text(
                                      'Today, ${visibleMessages.isNotEmpty ? visibleMessages.last.timestampLabel : '9:14 PM'}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w500,
                                        color: mutedColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                },
              ),
            ),
            if (_showScrollToBottom)
              Positioned(
                right: AppSpacing.md,
                bottom: 12,
                child: _FloatingScrollToBottomButton(
                  isDark: isDark,
                  onTap: () => _scrollToBottom(),
                ),
              ),
          ],
        ),
      ),
      // Bottom Composer Dock
          ChatComposerBar(
            hintText: 'Message...',
            focusNode: _composerFocusNode,
            replyPreviewText:
                _replyingTo != null ? _replyPreviewTextFor(_replyingTo!) : null,
            replyPreviewSender: _replyingTo != null
                ? _replySenderFor(_replyingTo!, conversation)
                : null,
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

class _ChatHeaderSubtitle extends StatelessWidget {
  const _ChatHeaderSubtitle({
    required this.conversation,
    required this.isPeerTyping,
    required this.revealedIdentity,
    required this.mutedColor,
    required this.typingAccent,
    required this.onlineColor,
    required this.revealedColor,
  });

  final ChatConversation conversation;
  final bool isPeerTyping;
  final String? revealedIdentity;
  final Color mutedColor;
  final Color typingAccent;
  final Color onlineColor;
  final Color revealedColor;

  @override
  Widget build(BuildContext context) {
    final String? statusText;
    final Color statusColor;
    final FontWeight statusWeight;

    if (isPeerTyping) {
      statusText = 'Typing...';
      statusColor = typingAccent;
      statusWeight = FontWeight.w600;
    } else if (revealedIdentity != null) {
      statusText = revealedIdentity;
      statusColor = revealedColor;
      statusWeight = FontWeight.w500;
    } else if (conversation.isOnline) {
      statusText = 'Active now';
      statusColor = onlineColor;
      statusWeight = FontWeight.w500;
    } else if (conversation.presenceLabel != null &&
        conversation.presenceLabel!.trim().isNotEmpty) {
      statusText = conversation.presenceLabel!.trim();
      statusColor = mutedColor;
      statusWeight = FontWeight.w400;
    } else if (!conversation.hasGenderLabel) {
      statusText = 'Offline';
      statusColor = mutedColor;
      statusWeight = FontWeight.w400;
    } else {
      statusText = null;
      statusColor = mutedColor;
      statusWeight = FontWeight.w400;
    }

    if (statusText == null) {
      return const SizedBox.shrink();
    }

    return Text(
      statusText,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: statusWeight,
        color: statusColor,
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
        isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose;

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
        ? const Color(0xFF1C1C21)
        : const Color(0xFFEFEFEF);
    final borderColor = widget.isDark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.05);
    final dotColor =
        widget.isDark ? AppColors.darkInkGray : AppColors.lightInkMuted;

    return Semantics(
      key: const ValueKey<String>('chat_typing_indicator'),
      container: true,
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
        ? AppColors.darkRose.withValues(alpha: 0.22)
        : AppColors.lightRose.withValues(alpha: 0.14);

    return Material(
      color: isSelected ? selectedBg : Colors.transparent,
      shape: CircleBorder(
        side: BorderSide(
          color: isSelected
              ? (isDark ? const Color(0xFFFF3B5C) : AppColors.lightRose)
              : Colors.transparent,
          width: 1.5,
        ),
      ),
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

class _FloatingScrollToBottomButton extends StatelessWidget {
  const _FloatingScrollToBottomButton({
    required this.isDark,
    required this.onTap,
  });

  final bool isDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = isDark
        ? const Color(0xFF1C1C21).withValues(alpha: 0.88)
        : Colors.white.withValues(alpha: 0.92);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.12)
        : Colors.black.withValues(alpha: 0.08);
    final iconColor = isDark ? Colors.white : AppColors.lightInkPrimary;

    return Semantics(
      button: true,
      label: 'Jump to latest message',
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Material(
            color: bg,
            shape: CircleBorder(
              side: BorderSide(color: borderColor, width: 1),
            ),
            child: InkWell(
              onTap: () {
                unawaited(HapticFeedback.selectionClick());
                onTap();
              },
              customBorder: const CircleBorder(),
              child: SizedBox(
                width: AppSpacing.minTouchTarget,
                height: AppSpacing.minTouchTarget,
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 24,
                  color: iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
