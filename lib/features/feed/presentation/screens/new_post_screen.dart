import 'dart:async' show unawaited;
import 'dart:io';
import 'dart:ui' show PathMetric;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/media/media_upload_service.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/session/session_provider.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/gender_required_notice.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../../core/widgets/trashly_avatar.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_media_editor.dart';
import '../../../audio/domain/models/audio_models.dart';
import '../../../audio/presentation/providers/audio_provider.dart';
import '../../../audio/presentation/widgets/whisper_recorder_card.dart';
import '../../domain/models/feed_models.dart';
import '../providers/feed_provider.dart';

/// Full-screen post composer replicating Stitch `20`/`21`/`22` (Light) &
/// `44`/`45`/`46` (Dark) with live submission into [feedProvider].
class NewPostScreen extends ConsumerStatefulWidget {
  const NewPostScreen({
    super.key,
    this.initialWithPhotos = false,
    this.initialWithPoll = false,
    this.initialWithAudio = false,
  });

  final bool initialWithPhotos;
  final bool initialWithPoll;
  final bool initialWithAudio;

  @override
  ConsumerState<NewPostScreen> createState() => _NewPostScreenState();
}

class _NewPostScreenState extends ConsumerState<NewPostScreen> {
  final TextEditingController _bodyController = TextEditingController();
  final FocusNode _bodyFocusNode = FocusNode();
  final List<TextEditingController> _pollControllers =
      <TextEditingController>[
    TextEditingController(),
    TextEditingController(),
  ];

  final List<PreparedMediaFile> _attachedPhotos = <PreparedMediaFile>[];
  bool _pollActive = false;
  bool _pollAllowMultiple = false;
  bool _audioActive = false;
  bool _isAnon = false;
  bool _isSubmitting = false;
  double _uploadProgress = 0.0;

  @override
  void initState() {
    super.initState();
    _pollActive = widget.initialWithPoll;
    _audioActive = widget.initialWithAudio;
    _bodyController.addListener(_onComposerChanged);
    for (final c in _pollControllers) {
      c.addListener(_onComposerChanged);
    }
    if (widget.initialWithPhotos) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        unawaited(_pickGalleryPhotos());
      });
    }
  }

  @override
  void dispose() {
    _bodyController.removeListener(_onComposerChanged);
    _bodyController.dispose();
    _bodyFocusNode.dispose();
    for (final c in _pollControllers) {
      c.removeListener(_onComposerChanged);
      c.dispose();
    }
    super.dispose();
  }

  void _onComposerChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  bool get _hasPollOptionText =>
      _pollActive &&
      _pollControllers.any((c) => c.text.trim().isNotEmpty);

  bool _canPost({required bool hasReadyAudio}) =>
      !_isSubmitting &&
      (_bodyController.text.trim().isNotEmpty ||
          _attachedPhotos.isNotEmpty ||
          _hasPollOptionText ||
          hasReadyAudio);

  void _toggleAnon() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _isAnon = !_isAnon;
    });
  }

  void _togglePoll() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _pollActive = !_pollActive;
      if (!_pollActive) {
        _pollAllowMultiple = false;
      }
    });
  }

  void _toggleAudio() {
    unawaited(HapticFeedback.selectionClick());
    final next = !_audioActive;
    if (!next) {
      ref.read(audioProvider.notifier).resetRecording();
    }
    setState(() {
      _audioActive = next;
    });
  }

  void _addPollOption() {
    if (_pollControllers.length >= 4) {
      showStitchToast(context, 'Up to 4 poll options');
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    final controller = TextEditingController()..addListener(_onComposerChanged);
    setState(() {
      _pollControllers.add(controller);
    });
  }

  Future<void> _pickGalleryPhotos() async {
    final remaining = MediaUploadService.maxImagesPerPost - _attachedPhotos.length;
    if (remaining <= 0) {
      showStitchToast(context, 'Maximum 4 photos reached');
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    try {
      final picked = await ref
          .read(mediaUploadServiceProvider)
          .pickMultipleImages(remainingSlots: remaining);
      if (!mounted || picked.isEmpty) return;
      setState(() {
        _attachedPhotos.addAll(picked.take(remaining));
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      showStitchToast(
        context,
        error.message,
        icon: Icons.error_outline,
        iconColor: context.trashlyColors.error,
      );
    } catch (_) {
      if (!mounted) return;
      showStitchToast(context, 'Could not pick photos from gallery');
    }
  }

  Future<void> _pickCameraPhoto() async {
    if (_attachedPhotos.length >= MediaUploadService.maxImagesPerPost) {
      showStitchToast(context, 'Maximum 4 photos reached');
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    try {
      final picked = await ref
          .read(mediaUploadServiceProvider)
          .pickAndCompressImage(ImageSource.camera);
      if (!mounted || picked == null) return;
      setState(() {
        _attachedPhotos.add(picked);
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      showStitchToast(
        context,
        error.message,
        icon: Icons.error_outline,
        iconColor: context.trashlyColors.error,
      );
    } catch (_) {
      if (!mounted) return;
      showStitchToast(context, 'Could not capture photo');
    }
  }

  void _removePhoto(int index) {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _attachedPhotos.removeAt(index);
    });
  }

  Future<void> _editPhoto(int index) async {
    if (index < 0 || index >= _attachedPhotos.length) return;
    unawaited(HapticFeedback.selectionClick());
    final edited = await showTrashlyMediaEditor(
      context,
      initialMedia: _attachedPhotos[index],
      mediaService: ref.read(mediaUploadServiceProvider),
    );
    if (!mounted || edited == null) return;
    setState(() {
      if (index < _attachedPhotos.length) {
        _attachedPhotos[index] = edited;
      }
    });
  }

  void _insertToken(String token) {
    final text = _bodyController.text;
    final needsSpace = text.isNotEmpty && !text.endsWith(' ') && !text.endsWith('\n');
    final nextText = '$text${needsSpace ? ' ' : ''}$token';
    if (nextText.length > 500) return;
    _bodyController.value = TextEditingValue(
      text: nextText,
      selection: TextSelection.collapsed(offset: nextText.length),
    );
    _bodyFocusNode.requestFocus();
  }

  void _closeComposer() {
    ref.read(audioProvider.notifier).resetRecording();
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }
    GoRouter.maybeOf(context)?.go(AppRoutes.feed);
  }

  Future<void> _submitPost(AudioState audioState) async {
    final hasReadyAudio = _audioActive &&
        audioState.recordingStatus == RecordingStatus.readyToPublish &&
        audioState.recordingElapsedSeconds > 0;
    if (!_canPost(hasReadyAudio: hasReadyAudio)) return;
    unawaited(HapticFeedback.mediumImpact());

    final rawBody = _bodyController.text.trim();
    final pollOptions = _pollActive
        ? _pollControllers
            .map((c) => c.text.trim())
            .where((t) => t.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    if (_pollActive && pollOptions.length < 2) {
      showStitchToast(context, 'Enter at least 2 poll options');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _uploadProgress = 0.0;
    });

    try {
      final mediaService = ref.read(mediaUploadServiceProvider);
      final imageMediaIds = <String>[];
      for (var i = 0; i < _attachedPhotos.length; i++) {
        final uploaded = await mediaService.uploadViaPresign(
          media: _attachedPhotos[i],
          purpose: MediaUploadPurpose.postImage,
          onProgress: (p) {
            if (!mounted) return;
            setState(() {
              _uploadProgress = (i + p) / _attachedPhotos.length;
            });
          },
        );
        imageMediaIds.add(uploaded.mediaId);
      }

      String? audioMediaId;
      String? uploadedAudioUrl;
      String? uploadedAudioDuration;
      if (hasReadyAudio && audioState.localFilePath != null) {
        final uploadedAudio = await mediaService.uploadWhisperAudio(
          audioFile: File(audioState.localFilePath!),
          mask: audioState.selectedMask,
          durationSeconds: audioState.recordingElapsedSeconds,
          onProgress: (p) {
            if (!mounted) return;
            setState(() => _uploadProgress = p);
          },
        );
        audioMediaId = uploadedAudio.mediaId;
        uploadedAudioUrl = uploadedAudio.audioUrl;
        uploadedAudioDuration = uploadedAudio.durationLabel;
      }

      final resolvedBody = rawBody.isNotEmpty
          ? rawBody
          : (hasReadyAudio
              ? 'Anonymous campus whisper (${audioState.selectedMask.label} mask)'
              : (pollOptions.isNotEmpty
                  ? 'Vote in the campus poll below'
                  : 'Campus snapshot'));

      final firstLine = rawBody.split('\n').first.trim();
      final resolvedTitle = firstLine.isNotEmpty
          ? (firstLine.length > 72
              ? '${firstLine.substring(0, 69)}…'
              : firstLine)
          : (hasReadyAudio
              ? 'Campus Whisper (${audioState.selectedMask.label})'
              : (pollOptions.isNotEmpty ? 'Campus Poll' : 'Campus Snapshot'));

      final err = await ref.read(feedProvider.notifier).createPost(
            title: resolvedTitle,
            body: resolvedBody,
            kind: hasReadyAudio
                ? FeedPostKind.whisperAudio
                : FeedPostKind.standard,
            audience: 'campus',
            isAnon: _isAnon,
            imageMediaIds: imageMediaIds,
            audioMediaId: audioMediaId,
            voiceMask: hasReadyAudio ? audioState.selectedMask.name : null,
            fallbackAudioUrl: uploadedAudioUrl,
            fallbackDurationLabel: uploadedAudioDuration,
            pollOptions: pollOptions,
            pollAllowMultiple: _pollAllowMultiple,
            tags: <String>[
              if (hasReadyAudio)
                '#${audioState.selectedMask.label.replaceAll(' ', '')}',
              if (_isAnon) '#Anon',
            ],
          );

      if (!mounted) return;
      if (err != null) {
        setState(() => _isSubmitting = false);
        showStitchToast(
          context,
          err,
          icon: Icons.error_outline,
          iconColor: context.trashlyColors.error,
        );
        return;
      }

      if (_audioActive) {
        ref.read(audioProvider.notifier).resetRecording();
      }
      showStitchToast(
        context,
        'Posted to Trashly feed',
        icon: Icons.check_circle_outline,
      );
      _closeComposer();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      showStitchToast(
        context,
        error.message,
        icon: Icons.error_outline,
        iconColor: context.trashlyColors.error,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _isSubmitting = false);
      showStitchToast(
        context,
        'Could not upload media. Try again.',
        icon: Icons.error_outline,
        iconColor: context.trashlyColors.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    if (session.isGenderMissing) {
      return Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: TrashlyIconButton(
                    icon: Icons.close,
                    semanticLabel: 'Close composer',
                    onPressed: _closeComposer,
                  ),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 448),
                      child: GenderRequiredGateView(
                        featureTitle: 'Posting',
                        actionLabel: 'Back to Feed',
                        onAction: _closeComposer,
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
    final userHandle = session.formattedHandle.isEmpty
        ? 'Campus User'
        : session.formattedHandle;
    final userInitials = session.avatarInitials;
    final userAvatarEmoji = session.user.avatarEmoji;
    final audioState = ref.watch(audioProvider);
    final audioNotifier = ref.read(audioProvider.notifier);
    final hasReadyAudio = _audioActive &&
        audioState.recordingStatus == RecordingStatus.readyToPublish &&
        audioState.recordingElapsedSeconds > 0;
    final canPost = _canPost(hasReadyAudio: hasReadyAudio);
    final accentPink =
        isDark ? const Color(0xFFFB7185) : AppColors.lightBlueAccent;
    final accentSoft = isDark
        ? AppColors.darkRose.withValues(alpha: 0.16)
        : AppColors.lightBlueSoft;

    final postBg = canPost
        ? (isDark ? AppColors.darkRose : AppColors.lightInkPrimary)
        : (isDark
            ? AppColors.darkSurfaceElevated
            : AppColors.lightSurfaceSubtle);
    final postFg = canPost ? Colors.white : colors.inkMuted;

    final Widget anonToggleButton = Semantics(
      button: true,
      toggled: _isAnon,
      label: 'Anonymous mode',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _toggleAnon,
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
                duration: const Duration(milliseconds: 160),
                height: 36,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: _isAnon
                      ? (isDark
                          ? AppColors.darkRose
                          : AppColors.lightInkPrimary)
                      : (isDark
                          ? AppColors.darkSurfaceElevated
                          : AppColors.lightSurfaceSubtle),
                  borderRadius: AppRadius.fullAll,
                  border: _isAnon
                      ? null
                      : Border.all(
                          color: colors.border,
                          width: 1,
                        ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.visibility_off_outlined,
                      size: 16,
                      color: _isAnon ? Colors.white : colors.inkMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Anon',
                      style: textTheme.labelSmall?.copyWith(
                        color: _isAnon ? Colors.white : colors.inkMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          audioNotifier.resetRecording();
        }
      },
      child: Scaffold(
        resizeToAvoidBottomInset: true,
        backgroundColor: colors.canvas,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: <Widget>[
              // Sticky Header
              Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                decoration: BoxDecoration(
                  color: colors.canvas.withValues(alpha: 0.95),
                  border: Border(
                    bottom: BorderSide(color: colors.border, width: 1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    TrashlyIconButton(
                      icon: Icons.close,
                      semanticLabel: 'Close composer',
                      iconSize: 22,
                      visualSize: 40,
                      iconColor: colors.inkPrimary,
                      onPressed: _closeComposer,
                    ),
                    const SizedBox(width: AppSpacing.xxs),
                    const Expanded(
                      child: Text(
                        'New Post',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                    ),
                    anonToggleButton,
                    const SizedBox(width: AppSpacing.xxs),
                    Semantics(
                      button: true,
                      enabled: canPost,
                      label: 'Post',
                      child: Material(
                        color: Colors.transparent,
                        elevation: 0,
                        borderRadius: AppRadius.fullAll,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: canPost
                              ? () => unawaited(_submitPost(audioState))
                              : null,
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
                              duration: const Duration(milliseconds: 160),
                              height: 38,
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.md,
                              ),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: postBg,
                                borderRadius: AppRadius.fullAll,
                              ),
                              child: _isSubmitting
                                  ? const SizedBox.square(
                                      dimension: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(
                                      'Post',
                                      style: (textTheme.labelLarge ??
                                              const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ))
                                          .copyWith(color: postFg),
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

            // Scrollable Composer Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // Author & Audience Row
                    Row(
                      children: <Widget>[
                        TrashlyAvatar(
                          size: 44,
                          assetPath: _isAnon
                              ? TrashlyAnonAvatars.assetForKey(
                                  'new_post_preview',
                                )
                              : null,
                          emoji: _isAnon ? null : userAvatarEmoji,
                          initials: _isAnon ? 'AS' : userInitials,
                          backgroundColor: colors.surfacePill,
                          borderColor: colors.border,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: Align(
                              key: ValueKey<bool>(_isAnon),
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _isAnon ? 'Anonymous Student' : userHandle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyLarge?.copyWith(
                                  color: colors.inkPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    // Multiline Post Input
                    TextField(
                      controller: _bodyController,
                      focusNode: _bodyFocusNode,
                      maxLength: 500,
                      minLines: 4,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      buildCounter: (
                        _, {
                        required currentLength,
                        required isFocused,
                        maxLength,
                      }) =>
                          null,
                      style: textTheme.bodyLarge?.copyWith(
                        color: colors.inkPrimary,
                        height: 1.5,
                      ),
                      decoration: InputDecoration(
                        hintText: "What's on your mind?",
                        hintStyle: textTheme.bodyLarge?.copyWith(
                          color: colors.inkMuted,
                        ),
                        filled: true,
                        fillColor: colors.surfaceRecessed,
                        contentPadding: const EdgeInsets.all(AppSpacing.md),
                        border: OutlineInputBorder(
                          borderRadius: AppRadius.inputAll,
                          borderSide: BorderSide(color: colors.border, width: 1),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: AppRadius.inputAll,
                          borderSide: BorderSide(color: colors.border, width: 1),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: AppRadius.inputAll,
                          borderSide: BorderSide(color: accentPink, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // Toggleable Whisper Audio Recorder Card
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _audioActive
                          ? Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.md,
                              ),
                              child: WhisperRecorderCard(
                                selectedMask: audioState.selectedMask,
                                recordingStatus: audioState.recordingStatus,
                                recordingElapsedSeconds:
                                    audioState.recordingElapsedSeconds,
                                waveformBars: audioState.waveformBars,
                                isPreviewPlaying: audioState.isPreviewPlaying,
                                previewProgress: audioState.previewProgress,
                                errorMessage: audioState.errorMessage,
                                onSelectMask: audioNotifier.selectMask,
                                onToggleRecording: () => unawaited(
                                  audioNotifier.toggleRecording(),
                                ),
                                onTogglePreview: () => unawaited(
                                  audioNotifier.togglePreviewPlayback(),
                                ),
                                onResetRecording: audioNotifier.resetRecording,
                                onClose: _toggleAudio,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    // Toggleable Campus Poll Card
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.topCenter,
                      child: _pollActive
                          ? Padding(
                              padding: const EdgeInsets.only(
                                bottom: AppSpacing.md,
                              ),
                              child: _PollComposerCard(
                                controllers: _pollControllers,
                                accentColor: accentPink,
                                allowMultiple: _pollAllowMultiple,
                                onToggleAllowMultiple: (value) {
                                  unawaited(HapticFeedback.selectionClick());
                                  setState(() {
                                    _pollAllowMultiple = value;
                                  });
                                },
                                onRemovePoll: _togglePoll,
                                onAddOption: _addPollOption,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),

                    // Attached Photos Grid (2x2)
                    if (_attachedPhotos.isNotEmpty) ...<Widget>[
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _attachedPhotos.length,
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: AppSpacing.xs,
                          mainAxisSpacing: AppSpacing.xs,
                          childAspectRatio: 4 / 3,
                        ),
                        itemBuilder: (context, index) {
                          final photo = _attachedPhotos[index];
                          return _AttachedPhotoTile(
                            spec: photo,
                            index: index,
                            onEdit: () => unawaited(_editPhoto(index)),
                            onRemove: () => _removePhoto(index),
                          );
                        },
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],

                    // Dashed Add Photos Box (up to 4 photos)
                    if (_isSubmitting && _uploadProgress > 0)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: LinearProgressIndicator(value: _uploadProgress),
                      ),
                    if (_attachedPhotos.length < 4)
                      _AddPhotosDashedButton(
                        attachedCount: _attachedPhotos.length,
                        onTap: () => unawaited(_pickGalleryPhotos()),
                      ),
                  ],
                ),
              ),
            ),

            // Sticky Bottom Toolbar
            Container(
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkCardSurface.withValues(alpha: 0.95)
                    : AppColors.lightSurface.withValues(alpha: 0.95),
                border: Border(
                  top: BorderSide(color: colors.border, width: 1),
                ),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: <Widget>[
                              _ToolbarIconButton(
                                icon: Icons.photo_library_outlined,
                                semanticLabel: 'Photo or gallery',
                                isActive: _attachedPhotos.isNotEmpty,
                                activeColor: accentPink,
                                activeBg: accentSoft,
                                onPressed: () => unawaited(_pickGalleryPhotos()),
                              ),
                              _ToolbarIconButton(
                                icon: Icons.photo_camera_outlined,
                                semanticLabel: 'Camera',
                                isActive: false,
                                activeColor: accentPink,
                                activeBg: accentSoft,
                                onPressed: () => unawaited(_pickCameraPhoto()),
                              ),
                              _ToolbarIconButton(
                                icon: Icons.poll_outlined,
                                semanticLabel: 'Add poll',
                                isActive: _pollActive,
                                activeColor: accentPink,
                                activeBg: accentSoft,
                                onPressed: _togglePoll,
                              ),
                              _ToolbarIconButton(
                                icon: Icons.graphic_eq,
                                semanticLabel: 'Record audio',
                                isActive: _audioActive,
                                activeColor: accentPink,
                                activeBg: accentSoft,
                                onPressed: _toggleAudio,
                              ),
                              _ToolbarIconButton(
                                icon: Icons.alternate_email,
                                semanticLabel: 'Tag or mention',
                                isActive: false,
                                activeColor: accentPink,
                                activeBg: accentSoft,
                                onPressed: () => _insertToken('@'),
                              ),
                              _ToolbarIconButton(
                                icon: Icons.mood_outlined,
                                semanticLabel: 'Add emoji',
                                isActive: false,
                                activeColor: accentPink,
                                activeBg: accentSoft,
                                onPressed: () => _insertToken('✨'),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 160),
                        style: AppTypography.tabular(
                          textTheme.labelSmall ??
                              const TextStyle(fontSize: 11),
                        ).copyWith(
                          color: _bodyController.text.length >= 500
                              ? colors.error
                              : (_bodyController.text.length >= 450
                                  ? colors.accentOrange
                                  : colors.inkMuted),
                        ),
                        child: Text('${_bodyController.text.length}/500'),
                      ),
                    ],
                  ),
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

class _PollComposerCard extends StatelessWidget {
  const _PollComposerCard({
    required this.controllers,
    required this.accentColor,
    required this.allowMultiple,
    required this.onToggleAllowMultiple,
    required this.onRemovePoll,
    required this.onAddOption,
  });

  final List<TextEditingController> controllers;
  final Color accentColor;
  final bool allowMultiple;
  final ValueChanged<bool> onToggleAllowMultiple;
  final VoidCallback onRemovePoll;
  final VoidCallback onAddOption;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final fieldBg =
        isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: BorderRadius.circular(AppRadius.input),
        border: Border.all(color: colors.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(Icons.poll_outlined, size: 18, color: accentColor),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Campus Poll',
                  style: textTheme.labelLarge?.copyWith(
                    color: colors.inkPrimary,
                  ),
                ),
              ),
              TrashlyIconButton(
                icon: Icons.close,
                semanticLabel: 'Remove poll',
                visualSize: 32,
                iconSize: 18,
                iconColor: colors.inkMuted,
                onPressed: onRemovePoll,
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          for (var i = 0; i < controllers.length; i++) ...<Widget>[
            TextField(
              controller: controllers[i],
              style: textTheme.bodySmall?.copyWith(color: colors.inkPrimary),
              decoration: InputDecoration(
                hintText: i >= 2 ? 'Option ${i + 1} (optional)' : 'Option ${i + 1}',
                hintStyle: textTheme.bodySmall?.copyWith(color: colors.inkMuted),
                filled: true,
                fillColor: fieldBg,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: 12,
                ),
                border: OutlineInputBorder(
                  borderRadius: AppRadius.mdAll,
                  borderSide: BorderSide(color: colors.border, width: 1),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: AppRadius.mdAll,
                  borderSide: BorderSide(color: colors.border, width: 1),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: AppRadius.mdAll,
                  borderSide: BorderSide(color: accentColor, width: 1.5),
                ),
              ),
            ),
            if (i < controllers.length - 1) const SizedBox(height: AppSpacing.xs),
          ],
          const SizedBox(height: AppSpacing.xs),
          Semantics(
            toggled: allowMultiple,
            label: 'Allow multiple choices',
            child: InkWell(
              borderRadius: AppRadius.mdAll,
              onTap: () => onToggleAllowMultiple(!allowMultiple),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSpacing.minTouchTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        allowMultiple
                            ? Icons.check_box_rounded
                            : Icons.check_box_outline_blank_rounded,
                        size: 20,
                        color: allowMultiple ? accentColor : colors.inkMuted,
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Expanded(
                        child: Text(
                          'Allow multiple choices',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                      Switch.adaptive(
                        value: allowMultiple,
                        activeTrackColor: accentColor,
                        onChanged: onToggleAllowMultiple,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xxs,
            children: <Widget>[
              TextButton.icon(
                style: TextButton.styleFrom(
                  minimumSize: const Size(
                    AppSpacing.minTouchTarget,
                    AppSpacing.minTouchTarget,
                  ),
                  foregroundColor: accentColor,
                ),
                onPressed: onAddOption,
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  'Add option',
                  style: textTheme.labelSmall?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                'Ends in 24h',
                style: textTheme.labelSmall?.copyWith(color: colors.inkMuted),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AttachedPhotoTile extends StatelessWidget {
  const _AttachedPhotoTile({
    required this.spec,
    required this.index,
    required this.onEdit,
    required this.onRemove,
  });

  final PreparedMediaFile spec;
  final int index;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color:
            isDark ? AppColors.darkSurfaceElevated : AppColors.lightSurfaceSubtle,
        borderRadius: AppRadius.inputAll,
        border: Border.all(color: colors.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          GestureDetector(
            onTap: onEdit,
            child: Image.file(
              spec.file,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Center(
                child: Icon(
                  Icons.image_outlined,
                  size: 28,
                  color: colors.inkMuted,
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: TrashlyIconButton(
              icon: Icons.close,
              semanticLabel: 'Remove photo ${index + 1}',
              visualSize: 30,
              iconSize: 16,
              backgroundColor: colors.inkPrimary.withValues(alpha: 0.8),
              iconColor: colors.canvas,
              onPressed: onRemove,
            ),
          ),
          Positioned(
            right: 6,
            bottom: 6,
            child: Material(
              color: Colors.black.withValues(alpha: 0.72),
              borderRadius: AppRadius.fullAll,
              child: InkWell(
                onTap: onEdit,
                borderRadius: AppRadius.fullAll,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(Icons.tune, size: 12, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        'Edit',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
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

class _AddPhotosDashedButton extends StatelessWidget {
  const _AddPhotosDashedButton({
    required this.attachedCount,
    required this.onTap,
  });

  final int attachedCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isCompact = attachedCount > 0;

    return Material(
      color: colors.cardSurface,
      borderRadius: AppRadius.inputAll,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.inputAll,
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: colors.border,
            radius: AppRadius.input,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Padding(
              padding: EdgeInsets.all(isCompact ? AppSpacing.md : AppSpacing.xl),
              child: isCompact
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          size: 20,
                          color: colors.inkPrimary,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Flexible(
                          child: Text(
                            'Add photos',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: colors.inkPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '($attachedCount/4)',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.inkMuted,
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceElevated
                                : AppColors.lightSurfaceSubtle,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 22,
                            color: colors.inkPrimary,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Add photos',
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Up to 4 photos (0/4)',
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.inkMuted,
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

class _ToolbarIconButton extends StatelessWidget {
  const _ToolbarIconButton({
    required this.icon,
    required this.semanticLabel,
    required this.isActive,
    required this.activeColor,
    required this.activeBg,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final bool isActive;
  final Color activeColor;
  final Color activeBg;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    return TrashlyIconButton(
      icon: icon,
      semanticLabel: semanticLabel,
      visualSize: 38,
      iconSize: 21,
      iconColor: isActive ? activeColor : colors.inkPrimary,
      backgroundColor: isActive ? activeBg : null,
      onPressed: onPressed,
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({
    required this.color,
    required this.radius,
  });

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const dashWidth = 6.0;
    const dashSpace = 4.0;
    for (final PathMetric metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = distance + dashWidth;
        canvas.drawPath(
          metric.extractPath(distance, next.clamp(0.0, metric.length)),
          paint,
        );
        distance = next + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) {
    return color != oldDelegate.color || radius != oldDelegate.radius;
  }
}
