import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/trashly_icon_button.dart';

/// Shared X-style inline whisper audio player used on both Feed and Thread cards.
class WhisperAudioPlayer extends StatelessWidget {
  const WhisperAudioPlayer({
    super.key,
    required this.durationLabel,
    required this.waveformBars,
    required this.isPlaying,
    required this.onTogglePlay,
    this.progress = 0.0,
    this.voiceMask,
    this.compact = false,
  });

  final String durationLabel;
  final List<double> waveformBars;
  final bool isPlaying;
  final VoidCallback onTogglePlay;
  final double progress;
  final String? voiceMask;
  final bool compact;

  String? get _formattedMask {
    final raw = voiceMask?.trim();
    if (raw == null || raw.isEmpty) return null;
    final spaced = raw.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (m) => '${m.group(1)} ${m.group(2)}',
    );
    return spaced[0].toUpperCase() + spaced.substring(1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final maskLabel = _formattedMask;
    final accent = isDark ? AppColors.darkRose : colors.accentPurple;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: colors.surfaceRecessed,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isPlaying ? accent : colors.border,
          width: 1,
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: compact ? 6 : AppSpacing.xs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              TrashlyIconButton(
                icon: isPlaying ? Icons.pause : Icons.play_arrow,
                semanticLabel:
                    isPlaying ? 'Pause whisper audio' : 'Play whisper audio',
                visualSize: 40,
                iconSize: 22,
                backgroundColor:
                    isDark ? AppColors.darkRose : AppColors.lightInkPrimary,
                iconColor: Colors.white,
                onPressed: onTogglePlay,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: _WhisperWaveformBars(
                  bars: waveformBars,
                  isPlaying: isPlaying,
                  progress: progress,
                  activeColor: accent,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    isPlaying ? 'Playing · $durationLabel' : durationLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.tabular(
                      textTheme.labelMedium ?? const TextStyle(fontSize: 12),
                    ).copyWith(
                      color: isPlaying ? accent : colors.inkPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (maskLabel != null) ...<Widget>[
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.graphic_eq,
                          size: 11,
                          color: colors.inkMuted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          maskLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colors.inkMuted,
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhisperWaveformBars extends StatelessWidget {
  const _WhisperWaveformBars({
    required this.bars,
    required this.isPlaying,
    required this.progress,
    required this.activeColor,
  });

  final List<double> bars;
  final bool isPlaying;
  final double progress;
  final Color activeColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    final samples = bars.isEmpty
        ? const <double>[
            0.38,
            0.78,
            0.55,
            0.92,
            0.48,
            0.72,
            0.42,
            0.86,
            0.56,
            0.74,
            0.46,
            0.68,
          ]
        : bars;

    return LayoutBuilder(
      builder: (context, constraints) {
        const barWidth = 3.0;
        const barGap = 4.0;
        if (!constraints.hasBoundedWidth || constraints.maxWidth < barWidth) {
          return const SizedBox(height: 28);
        }
        final fitBars =
            ((constraints.maxWidth + barGap) / (barWidth + barGap)).floor();
        final barCount = fitBars.clamp(1, 28);
        final effectiveProgress =
            isPlaying ? (progress > 0.02 ? progress : 0.55) : 0.0;
        final activeSplit =
            isPlaying ? (barCount * effectiveProgress).round() : 0;

        return SizedBox(
          height: 28,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List<Widget>.generate(barCount, (index) {
              final sampleIdx = ((index / barCount) * samples.length)
                  .floor()
                  .clamp(0, samples.length - 1);
              final sample = samples[sampleIdx].clamp(0.2, 1.0);
              final barColor = isPlaying && index < activeSplit
                  ? activeColor
                  : colors.inkMuted.withValues(alpha: 0.42);
              return AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                width: barWidth,
                height: 24 * sample,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: AppRadius.fullAll,
                ),
              );
            }),
          ),
        );
      },
    );
  }
}
