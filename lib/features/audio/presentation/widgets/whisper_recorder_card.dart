import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_badge.dart';
import '../../../../core/widgets/trashly_button.dart';
import '../../../../core/widgets/trashly_icon_button.dart';
import '../../../../core/widgets/trashly_pulse_dot.dart';
import '../../domain/models/audio_models.dart';
import 'whisper_waveform.dart';

/// Inline 45-second scrambled whisper recorder with 4 voice modulation masks,
/// designed to be embedded inside [NewPostScreen].
class WhisperRecorderCard extends StatelessWidget {
  const WhisperRecorderCard({
    super.key,
    required this.selectedMask,
    required this.recordingStatus,
    required this.recordingElapsedSeconds,
    required this.onSelectMask,
    required this.onToggleRecording,
    required this.onResetRecording,
    this.onTogglePreview,
    this.isPreviewPlaying = false,
    this.previewProgress = 0.0,
    this.waveformBars = const <double>[],
    this.errorMessage,
    this.onClose,
  });

  final VoiceModulationMask selectedMask;
  final RecordingStatus recordingStatus;
  final int recordingElapsedSeconds;
  final ValueChanged<VoiceModulationMask> onSelectMask;
  final VoidCallback onToggleRecording;
  final VoidCallback onResetRecording;
  final VoidCallback? onTogglePreview;
  final bool isPreviewPlaying;
  final double previewProgress;
  final List<double> waveformBars;
  final String? errorMessage;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final isRecording = recordingStatus == RecordingStatus.recording;
    final isReady = recordingStatus == RecordingStatus.readyToPublish;

    final clampedSeconds = recordingElapsedSeconds.clamp(
      0,
      kMaxWhisperRecordingSeconds,
    );
    final timerText =
        '${formatRecorderTimer(clampedSeconds)} / ${formatRecorderTimer(kMaxWhisperRecordingSeconds)}';

    final statusCopy = switch (recordingStatus) {
      RecordingStatus.idle => '$timerText · Tap to record',
      RecordingStatus.recording =>
        '$timerText · Recording (${selectedMask.label})',
      RecordingStatus.readyToPublish => '$timerText · Ready to post',
    };

    final wellBg = isRecording
        ? colors.accentRedTint.withValues(alpha: isDark ? 0.55 : 0.65)
        : (isDark ? colors.surfaceRecessed : AppColors.lightSurfaceSubtle);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: colors.cardSurface,
        borderRadius: AppRadius.inputAll,
        border: Border.all(
          color: isRecording ? colors.accentRed : colors.border,
          width: isRecording ? 1.5 : 1,
        ),
        boxShadow: isDark
            ? null
            : <BoxShadow>[
                BoxShadow(
                  color: AppColors.lightInkPrimary.withValues(alpha: 0.04),
                  blurRadius: 4,
                  offset: const Offset(0, 1),
                ),
              ],
      ),
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xxs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          'Record a Whisper Tape',
                          style: textTheme.titleMedium?.copyWith(
                            color: colors.inkPrimary,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.17,
                          ),
                        ),
                        const TrashlyBadge(
                          label: 'Scrambled',
                          tone: TrashlyBadgeTone.purge,
                          uppercase: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      'Voice notes up to 45s with live pitch masking',
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isRecording
                      ? colors.accentRedTint
                      : (isDark
                          ? colors.surfaceRecessed
                          : AppColors.lightSurfaceSubtle),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isRecording ? colors.accentRedBorder : colors.border,
                    width: 1,
                  ),
                ),
                child: Icon(
                  Icons.graphic_eq,
                  size: 20,
                  color: isRecording ? colors.accentRed : colors.inkPrimary,
                ),
              ),
              if (onClose != null) ...<Widget>[
                const SizedBox(width: AppSpacing.xxs),
                TrashlyIconButton(
                  icon: Icons.close,
                  semanticLabel: 'Remove audio recorder',
                  visualSize: 36,
                  iconSize: 18,
                  iconColor: colors.inkMuted,
                  onPressed: onClose,
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'VOICE MODULATION MASK',
            style: textTheme.labelSmall?.copyWith(
              color: colors.inkMuted,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: <Widget>[
              for (final mask in VoiceModulationMask.values)
                _SelectablePill(
                  label: mask.label,
                  isSelected: selectedMask == mask,
                  enabled: !isRecording,
                  onTap: () => onSelectMask(mask),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.md,
            ),
            decoration: BoxDecoration(
              color: wellBg,
              borderRadius: AppRadius.inputAll,
              border: Border.all(
                color: isRecording ? colors.accentRedBorder : colors.border,
                width: 1,
              ),
            ),
            child: Column(
              children: <Widget>[
                Semantics(
                  button: true,
                  excludeSemantics: true,
                  label: isRecording ? 'Stop recording' : 'Start recording',
                  onTap: () {
                    unawaited(HapticFeedback.mediumImpact());
                    onToggleRecording();
                  },
                  child: Material(
                    color: Colors.transparent,
                    elevation: 0,
                    shape: const CircleBorder(),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        unawaited(HapticFeedback.mediumImpact());
                        onToggleRecording();
                      },
                      borderRadius: AppRadius.fullAll,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minWidth: 64,
                          minHeight: 64,
                        ),
                        child: Center(
                          widthFactor: 1.0,
                          heightFactor: 1.0,
                          child: Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: isRecording
                                    ? colors.accentRed
                                    : colors.inkPrimary,
                                width: 2.5,
                              ),
                            ),
                            child: Center(
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                width: isRecording ? 28 : 40,
                                height: isRecording ? 28 : 40,
                                decoration: BoxDecoration(
                                  color: colors.brandRed,
                                  borderRadius: BorderRadius.circular(
                                    isRecording ? AppRadius.sm : AppRadius.full,
                                  ),
                                ),
                                child: Icon(
                                  isRecording ? Icons.stop : Icons.mic,
                                  size: isRecording ? 18 : 22,
                                  color: AppColors.darkInkPrimary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (isRecording) ...<Widget>[
                      TrashlyPulseDot(color: colors.accentRed, size: 8),
                      const SizedBox(width: AppSpacing.xs),
                    ],
                    Flexible(
                      child: Text(
                        statusCopy,
                        textAlign: TextAlign.center,
                        style: AppTypography.tabular(
                          textTheme.labelLarge ??
                              const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                        ).copyWith(
                          color:
                              isRecording ? colors.accentRed : colors.inkPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (errorMessage != null && errorMessage!.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    errorMessage!,
                    textAlign: TextAlign.center,
                    style: textTheme.labelSmall?.copyWith(
                      color: colors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: (isReady && clampedSeconds > 0)
                ? Column(
                    children: <Widget>[
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? colors.surfaceRecessed
                              : AppColors.lightSurfaceSubtle,
                          borderRadius: AppRadius.mdAll,
                          border: Border.all(color: colors.border, width: 1),
                        ),
                        child: Row(
                          children: <Widget>[
                            if (onTogglePreview != null) ...<Widget>[
                              TrashlyIconButton(
                                icon: isPreviewPlaying
                                    ? Icons.pause
                                    : Icons.play_arrow,
                                semanticLabel: isPreviewPlaying
                                    ? 'Pause recorded whisper'
                                    : 'Play recorded whisper',
                                visualSize: 36,
                                iconSize: 20,
                                backgroundColor: colors.primaryAction,
                                iconColor: colors.onPrimaryAction,
                                onPressed: onTogglePreview,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                            ],
                            TrashlyBadge(
                              label: selectedMask.label,
                              tone: TrashlyBadgeTone.purple,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: WhisperWaveform(
                                bars: waveformBars.isNotEmpty
                                    ? waveformBars
                                    : const <double>[0.35, 0.55, 0.45, 0.7],
                                progress:
                                    isPreviewPlaying ? previewProgress : 1.0,
                                isPlaying: true,
                              ),
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text(
                              formatWhisperSeconds(clampedSeconds),
                              style: AppTypography.tabular(
                                textTheme.labelMedium ??
                                    const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ).copyWith(color: colors.inkSecondary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TrashlyButton(
                        label: 'Discard Audio',
                        variant: TrashlyButtonVariant.ghost,
                        size: TrashlyButtonSize.compact,
                        isExpanded: true,
                        onPressed: onResetRecording,
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }
}

class _SelectablePill extends StatelessWidget {
  const _SelectablePill({
    required this.label,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    final bg = isSelected
        ? colors.primaryAction
        : (isDark ? colors.surfaceRecessed : AppColors.lightSurfaceSubtle);
    final fg = isSelected ? colors.onPrimaryAction : colors.inkPrimary;
    final borderColor = isSelected ? colors.primaryAction : colors.border;

    void handleTap() {
      unawaited(HapticFeedback.selectionClick());
      onTap();
    }

    return Semantics(
      button: true,
      selected: isSelected,
      enabled: enabled,
      excludeSemantics: true,
      label: label,
      onTap: enabled ? handleTap : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: enabled ? bg : bg.withValues(alpha: 0.5),
          borderRadius: AppRadius.fullAll,
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Material(
          color: Colors.transparent,
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.fullAll),
          clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? handleTap : null,
          borderRadius: AppRadius.fullAll,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: AppSpacing.minTouchTarget,
              minHeight: AppSpacing.minTouchTarget,
            ),
            child: Center(
              widthFactor: 1.0,
              heightFactor: 1.0,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.labelMedium?.copyWith(
                    color: enabled ? fg : fg.withValues(alpha: 0.6),
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  ),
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
