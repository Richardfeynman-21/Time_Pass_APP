import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';

/// Responsive planar waveform bar visualizer isolated in a [RepaintBoundary].
class WhisperWaveform extends StatelessWidget {
  const WhisperWaveform({
    super.key,
    required this.bars,
    this.progress = 0.0,
    this.isPlaying = false,
  });

  final List<double> bars;
  final double progress;
  final bool isPlaying;

  @override
  Widget build(BuildContext context) {
    final colors = context.trashlyColors;
    const maxHeight = 28.0;
    const minHeight = 6.0;

    return RepaintBoundary(
      child: SizedBox(
        height: AppSpacing.xxl,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final count = bars.length;
            if (count == 0 || constraints.maxWidth <= 0) {
              return const SizedBox.shrink();
            }

            // Compute bar width and gap so bars never overflow narrow widths.
            final totalGap = (count - 1) * 2.0;
            final rawBarWidth = (constraints.maxWidth - totalGap) / count;
            final maxPerBar = constraints.maxWidth / count;
            final barWidth =
                rawBarWidth.clamp(0.0, 3.0).clamp(0.0, maxPerBar);

            return Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                for (var i = 0; i < count; i++)
                  _WaveformBar(
                    width: barWidth,
                    height: minHeight +
                        ((maxHeight - minHeight) * bars[i].clamp(0.0, 1.0)),
                    color: _resolveBarColor(
                      colors: colors,
                      index: i,
                      count: count,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Color _resolveBarColor({
    required TrashlyColors colors,
    required int index,
    required int count,
  }) {
    if (!isPlaying) {
      return colors.inkMuted.withValues(alpha: 0.42);
    }
    final barRatio = (index + 1) / count;
    final active = progress <= 0 ? index == 0 : barRatio <= progress;
    return active ? colors.primaryAction : colors.inkGhost;
  }
}

class _WaveformBar extends StatelessWidget {
  const _WaveformBar({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: AppRadius.fullAll,
      ),
    );
  }
}
