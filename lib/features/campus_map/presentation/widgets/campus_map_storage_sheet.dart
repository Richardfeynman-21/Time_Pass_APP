import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../campus/presentation/widgets/campus_hub_glass_style.dart';
import '../../domain/models/campus_map_models.dart';
import '../providers/campus_map_provider.dart';

/// Opens the offline storage management bottom sheet for the installed campus map.
Future<void> showCampusMapStorageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => const _CampusMapStorageSheet(),
  );
}

class _CampusMapStorageSheet extends ConsumerWidget {
  const _CampusMapStorageSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ref.watch(campusMapControllerProvider);
    final controller = ref.read(campusMapControllerProvider.notifier);
    final manifest = state.localManifest;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        12,
        12,
        12,
        MediaQuery.paddingOf(context).bottom + 12,
      ),
      child: CampusGlassSurface(
        radius: 26,
        blurSigma: 20,
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: CampusHubGlassStyle.inkMuted(isDark)
                      .withValues(alpha: 0.35),
                  borderRadius: AppRadius.fullAll,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              'Offline Map Storage',
              style: CampusHubGlassStyle.editorial(
                fontSize: 20,
                color: CampusHubGlassStyle.inkPrimary(isDark),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            if (manifest != null) ...<Widget>[
              _StatRow(
                label: 'Campus',
                value: manifest.campusName,
                isDark: isDark,
              ),
              _StatRow(
                label: 'Installed Version',
                value: 'v${manifest.version}',
                isDark: isDark,
              ),
              _StatRow(
                label: 'Engine Format',
                value: 'MapLibre (${manifest.renderFormat.displayLabel})',
                isDark: isDark,
              ),
              _StatRow(
                label: 'Stored on Device',
                value: formatByteSize(state.diskUsageBytes),
                isDark: isDark,
              ),
              _StatRow(
                label: 'Venues Indexed',
                value: '${state.venues.length}',
                isDark: isDark,
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            FilledButton.icon(
              onPressed: state.isCheckingForUpdate || state.isBusy
                  ? null
                  : () async {
                      final hasUpdate =
                          await controller.checkForUpdate(silent: false);
                      if (!context.mounted) return;
                      if (hasUpdate) {
                        Navigator.of(context).pop();
                        unawaited(controller.startOrResumeDownload());
                      } else {
                        showStitchToast(
                          context,
                          'Your offline map is up to date.',
                          icon: Icons.check_circle_outline,
                        );
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: CampusHubGlassStyle.crimson,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(46),
                shape: const StadiumBorder(),
              ),
              icon: state.isCheckingForUpdate
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.sync_rounded, size: 18),
              label: Text(
                state.isCheckingForUpdate
                    ? 'Checking…'
                    : (state.hasUpdateAvailable
                        ? 'Download Update (v${state.remoteManifest!.version})'
                        : 'Check for Updates'),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: state.isBusy
                  ? null
                  : () {
                      Navigator.of(context).pop();
                      unawaited(
                        controller.startOrResumeDownload(forceFresh: true),
                      );
                    },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: const StadiumBorder(),
              ),
              icon: const Icon(Icons.download_for_offline_outlined, size: 18),
              label: const Text('Re-download Fresh Copy'),
            ),
            const SizedBox(height: AppSpacing.xs),
            TextButton.icon(
              onPressed: state.isBusy
                  ? null
                  : () async {
                      Navigator.of(context).pop();
                      await controller.removeOfflineMap();
                      if (context.mounted) {
                        showStitchToast(
                          context,
                          'Offline campus map removed from device.',
                          icon: Icons.delete_outline,
                        );
                      }
                    },
              style: TextButton.styleFrom(
                foregroundColor: CampusHubGlassStyle.crimsonText(isDark),
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: const Text('Delete Offline Map'),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.value,
    required this.isDark,
  });

  final String label;
  final String value;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: CampusHubGlassStyle.inkMuted(isDark),
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: CampusHubGlassStyle.inkPrimary(isDark),
            ),
          ),
        ],
      ),
    );
  }
}
