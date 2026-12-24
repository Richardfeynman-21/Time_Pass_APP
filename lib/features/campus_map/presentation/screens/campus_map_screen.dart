import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../campus/presentation/widgets/campus_hub_glass_style.dart';
import '../../domain/models/campus_map_models.dart';
import '../providers/campus_map_provider.dart';
import '../widgets/campus_map_download_panel.dart';
import '../widgets/campus_map_storage_sheet.dart';
import '../widgets/campus_map_viewport.dart';

/// Offline-first Campus Map screen powered by MapLibre Native.
///
/// Flow:
/// 1. Checks local device storage first (`<documents>/campus_map/active/`).
/// 2. If missing/corrupted, displays [CampusMapDownloadPanel] to stream,
///    verify (SHA-256), extract, and store the backend map bundle locally.
/// 3. Once installed, loads [CampusMapViewport] immediately offline and runs
///    silent background version checks against the backend API.
class CampusMapScreen extends ConsumerStatefulWidget {
  const CampusMapScreen({
    super.key,
    this.venueId,
    this.eventTitle,
  });

  final String? venueId;
  final String? eventTitle;

  @override
  ConsumerState<CampusMapScreen> createState() => _CampusMapScreenState();
}

class _CampusMapScreenState extends ConsumerState<CampusMapScreen> {
  final GlobalKey<CampusMapViewportState> _viewportKey =
      GlobalKey<CampusMapViewportState>();
  bool _is3dEnabled = true;
  CampusVenue? _selectedVenue;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(campusMapControllerProvider.notifier).ensureInitialized());
    });
  }

  void _toggle3d() {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _is3dEnabled = !_is3dEnabled);
  }

  void _recenter() {
    unawaited(HapticFeedback.selectionClick());
    unawaited(_viewportKey.currentState?.recenter());
  }

  Future<void> _openVenuePicker(List<CampusVenue> venues) async {
    if (venues.isEmpty) {
      showStitchToast(
        context,
        'No searchable venues included in this map bundle.',
        icon: Icons.location_off_outlined,
      );
      return;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showModalBottomSheet<CampusVenue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _QuickVenuePickerSheet(
        venues: venues,
        selectedVenueId: _selectedVenue?.venueId,
        isDark: isDark,
      ),
    );
    if (picked != null && mounted) {
      setState(() => _selectedVenue = picked);
      unawaited(_viewportKey.currentState?.focusVenue(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final state = ref.watch(campusMapControllerProvider);
    final controller = ref.read(campusMapControllerProvider.notifier);

    ref.listen<String?>(
      campusMapControllerProvider.select((s) => s.errorMessage),
      (prev, next) {
        if (next != null && next != prev && state.hasLocalMap && mounted) {
          showStitchToast(context, next, icon: Icons.error_outline);
          controller.dismissError();
        }
      },
    );

    final surface = isDark ? const Color(0xFF141821) : Colors.white;
    final ink = isDark ? Colors.white : const Color(0xFF0F172A);
    final muted = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    final effectiveVenue = _selectedVenue ?? state.findVenue(widget.venueId);

    // Loading disk inspection state.
    if (state.stage == MapDownloadStage.idle ||
        state.stage == MapDownloadStage.checking) {
      return Scaffold(
        backgroundColor: CampusHubGlassStyle.canvasColor(isDark),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(
                color: CampusHubGlassStyle.crimson,
              ),
              const SizedBox(height: 14),
              Text(
                'Loading offline campus map…',
                style: TextStyle(
                  fontSize: 13.5,
                  color: CampusHubGlassStyle.inkMuted(isDark),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // First-time download / error / paused state when no local map is stored.
    if (!state.hasLocalMap) {
      return Scaffold(
        backgroundColor: CampusHubGlassStyle.canvasColor(isDark),
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text(
            widget.eventTitle ?? 'Campus Map',
            style: TextStyle(color: ink, fontWeight: FontWeight.w700),
          ),
          iconTheme: IconThemeData(color: ink),
        ),
        body: CampusMapDownloadPanel(
          state: state,
          eventTitle: widget.eventTitle,
          onDownload: () => unawaited(controller.startOrResumeDownload()),
          onCancel: controller.cancelDownload,
          onRetry: () => unawaited(controller.startOrResumeDownload()),
        ),
      );
    }

    final manifest = state.localManifest!;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B0E14) : const Color(0xFFF0F2F5),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: CampusMapViewport(
              key: _viewportKey,
              manifest: manifest,
              highlightedVenue: effectiveVenue,
              is3dEnabled: _is3dEnabled,
            ),
          ),

          // Top floating chrome: Back + Search/Venue pill + Storage button.
          Positioned(
            top: topPad + 10,
            left: 12,
            right: 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Material(
                      color: surface,
                      shape: const CircleBorder(),
                      elevation: 4,
                      shadowColor: Colors.black.withValues(alpha: 0.16),
                      child: IconButton(
                        icon: Icon(Icons.arrow_back_rounded, color: ink),
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Material(
                        color: surface,
                        borderRadius: BorderRadius.circular(14),
                        elevation: 4,
                        shadowColor: Colors.black.withValues(alpha: 0.16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => unawaited(_openVenuePicker(state.venues)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.offline_pin_rounded,
                                  size: 17,
                                  color: CampusHubGlassStyle.tealIcon(isDark),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    effectiveVenue?.name ??
                                        '${manifest.campusName} · Search venues',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: ink,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.search_rounded,
                                  size: 18,
                                  color: muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: surface,
                      shape: const CircleBorder(),
                      elevation: 4,
                      shadowColor: Colors.black.withValues(alpha: 0.16),
                      child: IconButton(
                        tooltip: 'Offline Map Storage',
                        icon: Icon(Icons.storage_rounded, size: 20, color: ink),
                        onPressed: () =>
                            unawaited(showCampusMapStorageSheet(context)),
                      ),
                    ),
                  ],
                ),
                if (state.hasUpdateAvailable || state.isUpdatingInPlace) ...<Widget>[
                  const SizedBox(height: 8),
                  CampusMapUpdateBanner(
                    state: state,
                    onUpdate: () =>
                        unawaited(controller.startOrResumeDownload()),
                    onCancel: controller.cancelDownload,
                  ),
                ],
              ],
            ),
          ),

          // Right-side map controls: 3D/2D pitch toggle & Recenter.
          Positioned(
            right: 12,
            bottom: bottomPad + 116,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Material(
                  color: _is3dEnabled ? ink : surface,
                  borderRadius: AppRadius.fullAll,
                  elevation: 5,
                  shadowColor: Colors.black.withValues(alpha: 0.2),
                  child: InkWell(
                    borderRadius: AppRadius.fullAll,
                    onTap: _toggle3d,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 9,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            _is3dEnabled
                                ? Icons.view_in_ar_rounded
                                : Icons.layers_outlined,
                            size: 16,
                            color: _is3dEnabled
                                ? (isDark ? const Color(0xFF0F172A) : Colors.white)
                                : ink,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _is3dEnabled ? '3D' : '2D',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: _is3dEnabled
                                  ? (isDark
                                      ? const Color(0xFF0F172A)
                                      : Colors.white)
                                  : ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Material(
                  color: surface,
                  shape: const CircleBorder(),
                  elevation: 5,
                  shadowColor: Colors.black.withValues(alpha: 0.2),
                  child: IconButton(
                    tooltip: 'Recenter map',
                    icon: Icon(Icons.my_location_rounded, color: ink, size: 20),
                    onPressed: _recenter,
                  ),
                ),
              ],
            ),
          ),

          // Bottom summary card.
          Positioned(
            left: 12,
            right: 12,
            bottom: bottomPad + 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: surface,
                borderRadius: BorderRadius.circular(22),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.12),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: CampusHubGlassStyle.crimson.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.place_rounded,
                      color: CampusHubGlassStyle.crimson,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.eventTitle?.trim().isNotEmpty == true
                              ? widget.eventTitle!.trim()
                              : (effectiveVenue?.name ?? manifest.campusName),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          effectiveVenue != null
                              ? '${effectiveVenue.name} · Offline v${manifest.version}'
                              : 'Offline ${manifest.renderFormat.displayLabel} v${manifest.version}'
                                  ' · ${formatByteSize(state.diskUsageBytes)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: muted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Change venue',
                    onPressed: () => unawaited(_openVenuePicker(state.venues)),
                    icon: Icon(Icons.search_rounded, color: ink),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickVenuePickerSheet extends StatefulWidget {
  const _QuickVenuePickerSheet({
    required this.venues,
    required this.selectedVenueId,
    required this.isDark,
  });

  final List<CampusVenue> venues;
  final String? selectedVenueId;
  final bool isDark;

  @override
  State<_QuickVenuePickerSheet> createState() => _QuickVenuePickerSheetState();
}

class _QuickVenuePickerSheetState extends State<_QuickVenuePickerSheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final q = _query.trim().toLowerCase();
    final filtered = widget.venues
        .where(
          (v) =>
              q.isEmpty ||
              v.name.toLowerCase().contains(q) ||
              v.category.toLowerCase().contains(q) ||
              v.venueId.toLowerCase().contains(q),
        )
        .toList(growable: false);

    return DraggableScrollableSheet(
      initialChildSize: 0.65,
      minChildSize: 0.4,
      maxChildSize: 0.9,
      expand: false,
      builder: (context, scrollController) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
        child: CampusGlassSurface(
          radius: 26,
          blurSigma: 20,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            children: <Widget>[
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: CampusHubGlassStyle.inkMuted(isDark)
                      .withValues(alpha: 0.35),
                  borderRadius: AppRadius.fullAll,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                autofocus: true,
                onChanged: (value) => setState(() => _query = value),
                style: TextStyle(color: CampusHubGlassStyle.inkPrimary(isDark)),
                decoration: InputDecoration(
                  hintText: 'Search campus venues…',
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : const Color(0xFF0F172A).withValues(alpha: 0.05),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: filtered.length,
                  itemBuilder: (context, index) {
                    final venue = filtered[index];
                    final isSelected = venue.venueId == widget.selectedVenueId;
                    return ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      selected: isSelected,
                      leading: Icon(
                        Icons.location_on_outlined,
                        color: isSelected
                            ? CampusHubGlassStyle.crimson
                            : CampusHubGlassStyle.tealIcon(isDark),
                      ),
                      title: Text(
                        venue.name,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w600,
                          color: CampusHubGlassStyle.inkPrimary(isDark),
                        ),
                      ),
                      subtitle: Text(
                        venue.category.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          color: CampusHubGlassStyle.inkMuted(isDark),
                        ),
                      ),
                      onTap: () => Navigator.of(context).pop(venue),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
