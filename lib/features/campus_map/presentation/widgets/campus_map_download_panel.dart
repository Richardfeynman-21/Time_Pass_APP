import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../campus/presentation/widgets/campus_hub_glass_style.dart';
import '../../domain/models/campus_map_models.dart';

/// Full-screen liquid-glass card presented before an offline campus map is
/// installed (or while recovering from a failed/cancelled initial download).
class CampusMapDownloadPanel extends StatelessWidget {
  const CampusMapDownloadPanel({
    super.key,
    required this.state,
    required this.onDownload,
    required this.onCancel,
    required this.onRetry,
    this.eventTitle,
  });

  final MapDownloadState state;
  final VoidCallback onDownload;
  final VoidCallback onCancel;
  final VoidCallback onRetry;
  final String? eventTitle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final remote = state.remoteManifest;
    final isBusy = state.stage == MapDownloadStage.downloading ||
        state.stage == MapDownloadStage.verifying ||
        state.stage == MapDownloadStage.extracting;
    final hasPartial =
        state.stage == MapDownloadStage.cancelled && state.receivedBytes > 0;
    final isError = state.stage == MapDownloadStage.error;

    final sizeLabel = remote != null && remote.sizeBytes > 0
        ? formatByteSize(remote.sizeBytes)
        : 'Size shown on connect';

    final heading = remote != null
        ? 'Download ${remote.campusName} Map'
        : 'Download Offline Campus Map';

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: CampusGlassSurface(
            radius: 28,
            blurSigma: 18,
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: CampusHubGlassStyle.crimson.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: CampusHubGlassStyle.crimson.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Icon(
                      isError
                          ? Icons.cloud_off_rounded
                          : Icons.map_rounded,
                      size: 30,
                      color: CampusHubGlassStyle.crimson,
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: CampusHubGlassStyle.editorial(
                    fontSize: 22,
                    color: CampusHubGlassStyle.inkPrimary(isDark),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  eventTitle != null && eventTitle!.trim().isNotEmpty
                      ? 'Save the campus map locally once to navigate to "$eventTitle" offline.'
                      : 'Stored permanently on your device so campus maps load instantly — even without internet.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: CampusHubGlassStyle.inkBody(isDark),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _InfoChip(
                      icon: Icons.storage_rounded,
                      label: sizeLabel,
                      isDark: isDark,
                    ),
                    if (remote != null)
                      _InfoChip(
                        icon: Icons.layers_rounded,
                        label: '${remote.renderFormat.displayLabel} · v${remote.version}',
                        isDark: isDark,
                      ),
                    _InfoChip(
                      icon: Icons.offline_pin_outlined,
                      label: 'Works offline',
                      isDark: isDark,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.lg),
                if (isBusy) ...<Widget>[
                  _ProgressBlock(state: state, isDark: isDark),
                  const SizedBox(height: AppSpacing.md),
                  if (state.stage == MapDownloadStage.downloading)
                    OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: const StadiumBorder(),
                      ),
                      child: const Text('Cancel Download'),
                    ),
                ] else ...<Widget>[
                  if (isError && state.errorMessage != null) ...<Widget>[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: CampusHubGlassStyle.crimson.withValues(alpha: 0.1),
                        borderRadius: AppRadius.mdAll,
                        border: Border.all(
                          color: CampusHubGlassStyle.crimson.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        state.errorMessage!,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: CampusHubGlassStyle.crimsonText(isDark),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ] else if (hasPartial) ...<Widget>[
                    Text(
                      'Paused at ${formatByteSize(state.receivedBytes)}'
                      '${state.totalBytes > 0 ? ' of ${formatByteSize(state.totalBytes)}' : ''}',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: CampusHubGlassStyle.inkMuted(isDark),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  FilledButton.icon(
                    onPressed: isError ? onRetry : onDownload,
                    style: FilledButton.styleFrom(
                      backgroundColor: CampusHubGlassStyle.crimson,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: const StadiumBorder(),
                    ),
                    icon: Icon(
                      isError
                          ? Icons.refresh_rounded
                          : (hasPartial
                              ? Icons.play_arrow_rounded
                              : Icons.download_rounded),
                    ),
                    label: Text(
                      isError
                          ? 'Retry Download'
                          : (hasPartial
                              ? 'Resume Download'
                              : 'Download Offline Map'),
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact floating pill shown on top of the live map when a newer bundle
/// version is available on the backend or while an in-place update runs.
class CampusMapUpdateBanner extends StatelessWidget {
  const CampusMapUpdateBanner({
    super.key,
    required this.state,
    required this.onUpdate,
    required this.onCancel,
  });

  final MapDownloadState state;
  final VoidCallback onUpdate;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? const Color(0xFF141821) : Colors.white;
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    if (state.isUpdatingInPlace && state.isBusy) {
      final pct = (state.progress * 100).round();
      final label = switch (state.stage) {
        MapDownloadStage.verifying => 'Verifying update…',
        MapDownloadStage.extracting => 'Installing update…',
        _ => 'Updating map · $pct%',
      };
      return Material(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        elevation: 4,
        shadowColor: Colors.black.withValues(alpha: 0.18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: ink,
                      ),
                    ),
                  ),
                  if (state.stage == MapDownloadStage.downloading)
                    GestureDetector(
                      onTap: onCancel,
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: CampusHubGlassStyle.crimson,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: AppRadius.fullAll,
                child: LinearProgressIndicator(
                  value: state.stage == MapDownloadStage.downloading &&
                          state.totalBytes > 0
                      ? state.progress
                      : null,
                  minHeight: 4,
                  backgroundColor: muted.withValues(alpha: 0.2),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    CampusHubGlassStyle.crimson,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (!state.hasUpdateAvailable) return const SizedBox.shrink();
    final remote = state.remoteManifest!;
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(16),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          children: <Widget>[
            Icon(
              Icons.system_update_alt_rounded,
              size: 18,
              color: CampusHubGlassStyle.tealIcon(isDark),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Map v${remote.version} available'
                '${remote.sizeBytes > 0 ? ' (${formatByteSize(remote.sizeBytes)})' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: ink,
                ),
              ),
            ),
            FilledButton(
              onPressed: onUpdate,
              style: FilledButton.styleFrom(
                backgroundColor: CampusHubGlassStyle.crimson,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                shape: const StadiumBorder(),
              ),
              child: const Text(
                'Update',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProgressBlock extends StatelessWidget {
  const _ProgressBlock({
    required this.state,
    required this.isDark,
  });

  final MapDownloadState state;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final isIndeterminate = state.stage != MapDownloadStage.downloading ||
        state.totalBytes <= 0;
    final pct = (state.progress * 100).round();
    final stageLabel = switch (state.stage) {
      MapDownloadStage.verifying => 'Verifying SHA-256 checksum…',
      MapDownloadStage.extracting => 'Extracting & saving locally…',
      _ => 'Downloading map bundle…',
    };
    final bytesLabel = state.stage == MapDownloadStage.downloading &&
            state.totalBytes > 0
        ? '${formatByteSize(state.receivedBytes)} / ${formatByteSize(state.totalBytes)} ($pct%)'
        : state.stage == MapDownloadStage.downloading && state.receivedBytes > 0
            ? formatByteSize(state.receivedBytes)
            : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                stageLabel,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: CampusHubGlassStyle.inkPrimary(isDark),
                ),
              ),
            ),
            if (bytesLabel.isNotEmpty)
              Text(
                bytesLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: AppRadius.fullAll,
          child: LinearProgressIndicator(
            value: isIndeterminate ? null : state.progress,
            minHeight: 7,
            backgroundColor: isDark
                ? Colors.white.withValues(alpha: 0.1)
                : const Color(0xFF0F172A).withValues(alpha: 0.08),
            valueColor: const AlwaysStoppedAnimation<Color>(
              CampusHubGlassStyle.crimson,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    required this.isDark,
  });

  final IconData icon;
  final String label;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.07)
            : const Color(0xFF0F172A).withValues(alpha: 0.05),
        borderRadius: AppRadius.fullAll,
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : const Color(0xFF0F172A).withValues(alpha: 0.08),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            icon,
            size: 14,
            color: CampusHubGlassStyle.tealIcon(isDark),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: CampusHubGlassStyle.inkBody(isDark),
            ),
          ),
        ],
      ),
    );
  }
}
