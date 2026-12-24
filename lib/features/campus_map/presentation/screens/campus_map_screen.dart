import 'dart:async' show StreamSubscription, unawaited;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_radius.dart';
import '../../../../core/widgets/stitch_toast.dart';
import '../../../campus/presentation/widgets/campus_hub_glass_style.dart';
import '../../domain/models/campus_map_models.dart';
import '../../domain/services/campus_a_star_router.dart';
import '../providers/campus_map_provider.dart';
import '../widgets/campus_map_download_panel.dart';
import '../widgets/campus_map_storage_sheet.dart';
import '../widgets/campus_map_viewport.dart';

/// Offline-first Campus Map & Google Maps–style live walking navigation screen.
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
  static const double _offCampusMeters = 2500.0;
  static const double _snapToRouteMeters = 15.0;
  static const double _rerouteDriftMeters = 25.0;
  static const double _arrivalRadiusMeters = 18.0;
  static const double _previewRecomputeDriftMeters = 12.0;

  final GlobalKey<CampusMapViewportState> _viewportKey =
      GlobalKey<CampusMapViewportState>();

  bool _is3dEnabled = true;
  bool _isNavigating = false;
  bool _followUser = true;
  bool _hasArrived = false;
  bool _gpsStarted = false;
  bool _gpsOffCampus = false;
  bool _didFitInitialRoute = false;

  CampusVenue? _selectedVenue;
  CampusVenue? _manualStartVenue;
  MapGeoPoint? _rawGpsPoint;
  MapGeoPoint? _displayUserPoint;
  double? _userHeadingDegrees;
  MapGeoPoint? _lastRoutedStart;
  DateTime? _lastRerouteAt;
  String? _gpsStatusNote;

  CampusRouteResult? _activeRoute;
  double _remainingDistanceMeters = 0.0;
  double _distanceAlongMeters = 0.0;
  CampusAStarRouter? _router;
  CampusNavGraph? _routerGraph;
  StreamSubscription<Position>? _positionSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        ref.read(campusMapControllerProvider.notifier).ensureInitialized(),
      );
    });
  }

  @override
  void dispose() {
    unawaited(_positionSub?.cancel());
    super.dispose();
  }

  CampusVenue? _resolveDestination(MapDownloadState state) {
    if (_selectedVenue != null) return _selectedVenue;
    final matched = state.findVenue(widget.venueId);
    if (matched != null) return matched;
    if (widget.eventTitle != null && widget.eventTitle!.trim().isNotEmpty) {
      return state.findVenue(widget.eventTitle);
    }
    return null;
  }

  CampusVenue? _defaultStartVenue(MapDownloadState state) {
    return state.findVenue('NITW Main Gate') ??
        state.findVenue('Main Gate') ??
        (state.venues.isNotEmpty ? state.venues.first : null);
  }

  MapGeoPoint? _effectiveStartPoint(MapDownloadState state) {
    if (_manualStartVenue != null) {
      return MapGeoPoint(
        lat: _manualStartVenue!.lat,
        lng: _manualStartVenue!.lng,
      );
    }
    if (_rawGpsPoint != null && !_gpsOffCampus) {
      return _displayUserPoint ?? _rawGpsPoint;
    }
    final fallback = _defaultStartVenue(state);
    if (fallback != null) {
      return MapGeoPoint(lat: fallback.lat, lng: fallback.lng);
    }
    return null;
  }

  void _ensureRouterAndAutoRoute(MapDownloadState state) {
    final graph = state.navGraph;
    if (graph != null && !identical(graph, _routerGraph)) {
      _routerGraph = graph;
      _router = CampusAStarRouter(graph: graph);
    }

    if (!_gpsStarted && state.hasLocalMap) {
      _gpsStarted = true;
      unawaited(_startLiveGps(state));
    }

    final dest = _resolveDestination(state);
    if (dest != null && _selectedVenue == null) {
      // Cache auto-matched destination cleanly so user sees it selected immediately.
      _selectedVenue = dest;
    }

    if (_router != null && dest != null) {
      final start = _effectiveStartPoint(state);
      if (start != null) {
        final needsRecompute = _activeRoute == null ||
            _lastRoutedStart == null ||
            (!_isNavigating &&
                haversineDistanceMeters(_lastRoutedStart!, start) >=
                    _previewRecomputeDriftMeters);
        if (needsRecompute) {
          final route = _router!.computeRoute(
            start: start,
            destination: MapGeoPoint(lat: dest.lat, lng: dest.lng),
            destinationNodeId: dest.nodeId,
            destinationName: dest.name,
          );
          _lastRoutedStart = start;
          _activeRoute = route;
          _remainingDistanceMeters = route?.distanceMeters ?? 0.0;
          _distanceAlongMeters = 0.0;

          if (!_didFitInitialRoute && route != null) {
            _didFitInitialRoute = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              unawaited(_viewportKey.currentState?.fitRoute(route.polyline));
            });
          }
        }
      }
    }
  }

  Future<void> _startLiveGps(MapDownloadState state) async {
    final manifest = state.localManifest;
    if (manifest == null) return;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        setState(() => _gpsStatusNote = 'GPS off · Routing from Main Gate');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        setState(
          () => _gpsStatusNote = 'Location denied · Routing from Main Gate',
        );
        return;
      }

      try {
        final current = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            timeLimit: Duration(seconds: 6),
          ),
        );
        if (!mounted) return;
        _onGpsUpdate(current, manifest.center);
      } catch (_) {
        // Continue listening to position stream.
      }

      _positionSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 2,
        ),
      ).listen(
        (pos) {
          if (!mounted) return;
          _onGpsUpdate(pos, manifest.center);
        },
        onError: (_) {},
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _gpsStatusNote = 'GPS unavailable · Routing from Main Gate');
    }
  }

  void _onGpsUpdate(Position pos, MapGeoPoint campusCenter) {
    final raw = MapGeoPoint(lat: pos.latitude, lng: pos.longitude);
    final heading = (pos.heading.isFinite && pos.heading >= 0 && pos.speed > 0.3)
        ? pos.heading
        : _userHeadingDegrees;
    final offCampus =
        haversineDistanceMeters(raw, campusCenter) > _offCampusMeters;

    setState(() {
      _rawGpsPoint = raw;
      _userHeadingDegrees = heading;
      _gpsOffCampus = offCampus;
      _gpsStatusNote = offCampus
          ? 'Off campus · Previewing route from Main Gate'
          : null;
      if (!_isNavigating || offCampus || _manualStartVenue != null) {
        _displayUserPoint = raw;
      }
    });

    if (!_isNavigating || offCampus || _manualStartVenue != null) return;

    final state = ref.read(campusMapControllerProvider);
    final dest = _resolveDestination(state);
    if (dest == null) return;

    // Arrival check.
    final distToDest = haversineDistanceMeters(
      raw,
      MapGeoPoint(lat: dest.lat, lng: dest.lng),
    );
    if (distToDest <= _arrivalRadiusMeters && !_hasArrived) {
      unawaited(HapticFeedback.heavyImpact());
      setState(() {
        _hasArrived = true;
        _remainingDistanceMeters = 0.0;
        _displayUserPoint = MapGeoPoint(lat: dest.lat, lng: dest.lng);
      });
      showStitchToast(
        context,
        'You have arrived at ${dest.name}',
        icon: Icons.check_circle_rounded,
      );
      return;
    }

    final route = _activeRoute;
    if (route == null) {
      _recomputeRoute(state, dest, fitCamera: false);
      return;
    }

    final snap = route.snapPoint(raw);
    if (snap == null) return;

    final nextDisplay = snap.distanceFromRouteMeters <= _snapToRouteMeters
        ? snap.snappedPoint
        : raw;

    // Compute camera bearing toward the upcoming route step if GPS heading absent.
    var chaseBearing = heading;
    if (chaseBearing == null && snap.segmentIndex + 1 < route.polyline.length) {
      chaseBearing = bearingBetweenDegrees(
        route.polyline[snap.segmentIndex],
        route.polyline[snap.segmentIndex + 1],
      );
    }

    setState(() {
      _displayUserPoint = nextDisplay;
      _distanceAlongMeters = snap.distanceAlongMeters;
      _remainingDistanceMeters = snap.remainingDistanceMeters;
      _userHeadingDegrees = chaseBearing;
    });

    // Auto re-route if user drifts > 25m off the route (debounced).
    if (snap.distanceFromRouteMeters > _rerouteDriftMeters) {
      final now = DateTime.now();
      if (_lastRerouteAt == null ||
          now.difference(_lastRerouteAt!) > const Duration(seconds: 3)) {
        _lastRerouteAt = now;
        _recomputeRoute(state, dest, fitCamera: false);
        if (mounted) {
          showStitchToast(
            context,
            'Re-routing…',
            icon: Icons.alt_route_rounded,
          );
        }
      }
    }

    if (_followUser) {
      unawaited(
        _viewportKey.currentState?.followUser(
          nextDisplay,
          bearingDegrees: _userHeadingDegrees,
        ),
      );
    }
  }

  void _recomputeRoute(
    MapDownloadState state,
    CampusVenue destination, {
    required bool fitCamera,
  }) {
    final graph = state.navGraph;
    if (graph != null && !identical(graph, _routerGraph)) {
      _routerGraph = graph;
      _router = CampusAStarRouter(graph: graph);
    }
    final router = _router;
    final start = _effectiveStartPoint(state);
    if (router == null || start == null) {
      if (fitCamera) {
        unawaited(_viewportKey.currentState?.focusVenue(destination));
      }
      return;
    }

    final route = router.computeRoute(
      start: start,
      destination: MapGeoPoint(lat: destination.lat, lng: destination.lng),
      destinationNodeId: destination.nodeId,
      destinationName: destination.name,
    );
    setState(() {
      _activeRoute = route;
      _lastRoutedStart = start;
      _remainingDistanceMeters = route?.distanceMeters ?? 0.0;
      _distanceAlongMeters = 0.0;
      _hasArrived = false;
    });

    if (fitCamera) {
      if (route != null && route.polyline.length >= 2) {
        unawaited(_viewportKey.currentState?.fitRoute(route.polyline));
      } else {
        unawaited(_viewportKey.currentState?.focusVenue(destination));
      }
    }
  }

  void _startLiveNavigation(MapDownloadState state, CampusVenue destination) {
    unawaited(HapticFeedback.mediumImpact());
    if (_activeRoute == null) {
      _recomputeRoute(state, destination, fitCamera: false);
    }
    final start = _effectiveStartPoint(state);
    final route = _activeRoute;
    double? initialBearing;
    if (route != null && route.polyline.length >= 2) {
      initialBearing = bearingBetweenDegrees(
        route.polyline.first,
        route.polyline[1],
      );
    }

    setState(() {
      _isNavigating = true;
      _followUser = true;
      _hasArrived = false;
      _userHeadingDegrees = _userHeadingDegrees ?? initialBearing;
      _remainingDistanceMeters = route?.distanceMeters ?? 0.0;
      _distanceAlongMeters = 0.0;
    });

    if (start != null) {
      unawaited(
        _viewportKey.currentState?.followUser(
          start,
          bearingDegrees: _userHeadingDegrees,
        ),
      );
    }
  }

  void _stopLiveNavigation() {
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _isNavigating = false;
      _followUser = true;
      _hasArrived = false;
    });
    final route = _activeRoute;
    if (route != null && route.polyline.length >= 2) {
      unawaited(_viewportKey.currentState?.fitRoute(route.polyline));
    }
  }

  void _toggle3d() {
    unawaited(HapticFeedback.selectionClick());
    setState(() => _is3dEnabled = !_is3dEnabled);
  }

  void _recenter(MapDownloadState state) {
    unawaited(HapticFeedback.selectionClick());
    if (_isNavigating) {
      final start = _effectiveStartPoint(state);
      setState(() => _followUser = true);
      if (start != null) {
        unawaited(
          _viewportKey.currentState?.followUser(
            start,
            bearingDegrees: _userHeadingDegrees,
          ),
        );
      }
      return;
    }
    final route = _activeRoute;
    if (route != null && route.polyline.length >= 2) {
      unawaited(_viewportKey.currentState?.fitRoute(route.polyline));
      return;
    }
    unawaited(_viewportKey.currentState?.recenter());
  }

  Future<void> _openDestinationPicker(MapDownloadState state) async {
    final venues = state.venues;
    if (venues.isEmpty) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showModalBottomSheet<CampusVenue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _QuickVenuePickerSheet(
        venues: venues,
        selectedVenueId: _resolveDestination(state)?.venueId,
        hintText: 'Choose destination…',
        isDark: isDark,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedVenue = picked;
        _activeRoute = null;
        _lastRoutedStart = null;
        _hasArrived = false;
      });
      _recomputeRoute(state, picked, fitCamera: !_isNavigating);
    }
  }

  Future<void> _openStartVenuePicker(MapDownloadState state) async {
    final venues = state.venues;
    if (venues.isEmpty) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picked = await showModalBottomSheet<CampusVenue>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _QuickVenuePickerSheet(
        venues: venues,
        selectedVenueId: _manualStartVenue?.venueId,
        hintText: 'Choose starting point…',
        isDark: isDark,
      ),
    );
    if (picked != null && mounted) {
      setState(() {
        _manualStartVenue = picked;
        _activeRoute = null;
        _lastRoutedStart = null;
        _hasArrived = false;
      });
      final dest = _resolveDestination(state);
      if (dest != null) {
        _recomputeRoute(state, dest, fitCamera: true);
      }
    }
  }

  String _formatArrivalTime(int etaMinutes) {
    final eta = DateTime.now().add(Duration(minutes: etaMinutes));
    final h24 = eta.hour;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final mm = eta.minute.toString().padLeft(2, '0');
    final period = h24 >= 12 ? 'PM' : 'AM';
    return '$h12:$mm $period';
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
    _ensureRouterAndAutoRoute(state);

    final effectiveVenue = _resolveDestination(state);
    final startPoint = _effectiveStartPoint(state);
    final isUsingLiveGps =
        _manualStartVenue == null && _rawGpsPoint != null && !_gpsOffCampus;
    final startLabel = _manualStartVenue?.name ??
        (isUsingLiveGps
            ? 'My Location'
            : (_defaultStartVenue(state)?.name ?? 'Main Gate'));
    final activeRoute = _activeRoute;

    final remainingMeters = _isNavigating
        ? _remainingDistanceMeters
        : (activeRoute?.distanceMeters ?? 0.0);
    final remainingMinutes = math.max(
      1,
      (remainingMeters / kCampusWalkingSpeedMps / 60.0).ceil(),
    );
    final nextTurn = activeRoute?.nextStepForProgress(_distanceAlongMeters);

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B0E14) : const Color(0xFFF0F2F5),
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            child: CampusMapViewport(
              key: _viewportKey,
              manifest: manifest,
              venues: state.venues,
              highlightedVenue: effectiveVenue,
              routePoints: activeRoute?.polyline ?? const <MapGeoPoint>[],
              userLocation: startPoint,
              userHeadingDegrees: _userHeadingDegrees,
              isSimulatedStart: !isUsingLiveGps,
              is3dEnabled: _is3dEnabled,
              onUserPanGesture: () {
                if (_isNavigating && _followUser) {
                  setState(() => _followUser = false);
                }
              },
              topSafeInset: topPad + (_isNavigating ? 116.0 : 78.0),
              bottomSafeInset: bottomPad + (_isNavigating ? 96.0 : 154.0),
            ),
          ),

          // Top chrome: either Google Maps–style Turn Banner OR Search Bar.
          Positioned(
            top: topPad + 10,
            left: 12,
            right: 12,
            child: _isNavigating
                ? _TurnByTurnBanner(
                    hasArrived: _hasArrived,
                    destinationName:
                        effectiveVenue?.name ?? widget.eventTitle ?? 'Destination',
                    step: nextTurn?.step,
                    distanceToStepMeters: nextTurn?.distanceToStepMeters ?? 0,
                  )
                : Column(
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
                                onTap: () =>
                                    unawaited(_openDestinationPicker(state)),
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
                                        color: CampusHubGlassStyle.tealIcon(
                                          isDark,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          effectiveVenue?.name ??
                                              widget.venueId ??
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
                              icon: Icon(
                                Icons.storage_rounded,
                                size: 20,
                                color: ink,
                              ),
                              onPressed: () =>
                                  unawaited(showCampusMapStorageSheet(context)),
                            ),
                          ),
                        ],
                      ),
                      if (state.hasUpdateAvailable ||
                          state.isUpdatingInPlace) ...<Widget>[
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

          // Right-side map controls: 3D/2D & Recenter.
          Positioned(
            right: 12,
            bottom: bottomPad + (_isNavigating ? 106 : 164),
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
                  color: _isNavigating && !_followUser
                      ? const Color(0xFF1A73E8)
                      : surface,
                  shape: const CircleBorder(),
                  elevation: 5,
                  shadowColor: Colors.black.withValues(alpha: 0.2),
                  child: IconButton(
                    tooltip: _isNavigating && !_followUser
                        ? 'Re-center'
                        : 'Fit route',
                    icon: Icon(
                      _isNavigating && !_followUser
                          ? Icons.navigation_rounded
                          : Icons.my_location_rounded,
                      color: _isNavigating && !_followUser ? Colors.white : ink,
                      size: 20,
                    ),
                    onPressed: () => _recenter(state),
                  ),
                ),
              ],
            ),
          ),

          // Bottom bar: Active Live Navigation ETA bar OR Route Preview card.
          Positioned(
            left: 12,
            right: 12,
            bottom: bottomPad + 12,
            child: _isNavigating
                ? Container(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.55 : 0.16,
                          ),
                          blurRadius: 26,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      children: <Widget>[
                        Material(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.10)
                              : const Color(0xFF0F172A).withValues(alpha: 0.06),
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: 'Exit navigation',
                            icon: Icon(Icons.close_rounded, color: ink),
                            onPressed: _stopLiveNavigation,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                _hasArrived
                                    ? 'Arrived'
                                    : '$remainingMinutes min',
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: _hasArrived
                                      ? CampusHubGlassStyle.tealText(isDark)
                                      : const Color(0xFF16A34A),
                                ),
                              ),
                              Text(
                                _hasArrived
                                    ? (effectiveVenue?.name ?? 'Destination')
                                    : '${formatWalkingDistance(remainingMeters)} · ${_formatArrivalTime(remainingMinutes)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!_followUser)
                          FilledButton.tonalIcon(
                            onPressed: () => _recenter(state),
                            icon: const Icon(Icons.near_me_rounded, size: 16),
                            label: const Text('Re-center'),
                          ),
                      ],
                    ),
                  )
                : Container(
                    padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.5 : 0.12,
                          ),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: const Color(0xFF1A73E8)
                                    .withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                activeRoute != null
                                    ? Icons.directions_walk_rounded
                                    : Icons.place_rounded,
                                color: const Color(0xFF1A73E8),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    activeRoute != null
                                        ? '${activeRoute.formattedEta} · ${activeRoute.formattedDistance}'
                                        : (widget.eventTitle?.trim().isNotEmpty ==
                                                true
                                            ? widget.eventTitle!.trim()
                                            : (effectiveVenue?.name ??
                                                manifest.campusName)),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    effectiveVenue != null
                                        ? 'To ${effectiveVenue.name}'
                                        : (widget.venueId != null &&
                                                widget.venueId!.isNotEmpty
                                            ? 'Could not match "${widget.venueId}" — tap search'
                                            : 'Tap search to choose a destination'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Change destination',
                              onPressed: () =>
                                  unawaited(_openDestinationPicker(state)),
                              icon: Icon(Icons.search_rounded, color: ink),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: InkWell(
                                borderRadius: AppRadius.fullAll,
                                onTap: () =>
                                    unawaited(_openStartVenuePicker(state)),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : const Color(0xFF0F172A)
                                            .withValues(alpha: 0.05),
                                    borderRadius: AppRadius.fullAll,
                                  ),
                                  child: Row(
                                    children: <Widget>[
                                      Icon(
                                        isUsingLiveGps
                                            ? Icons.my_location_rounded
                                            : Icons.trip_origin_rounded,
                                        size: 14,
                                        color: isUsingLiveGps
                                            ? const Color(0xFF1A73E8)
                                            : CampusHubGlassStyle.tealIcon(
                                                isDark,
                                              ),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'From: $startLabel',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: ink,
                                          ),
                                        ),
                                      ),
                                      Icon(
                                        Icons.expand_more_rounded,
                                        size: 16,
                                        color: muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            if (effectiveVenue != null) ...<Widget>[
                              const SizedBox(width: 8),
                              FilledButton.icon(
                                onPressed: () => _startLiveNavigation(
                                  state,
                                  effectiveVenue,
                                ),
                                style: FilledButton.styleFrom(
                                  backgroundColor: const Color(0xFF1A73E8),
                                  foregroundColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  shape: const StadiumBorder(),
                                ),
                                icon: const Icon(
                                  Icons.navigation_rounded,
                                  size: 16,
                                ),
                                label: const Text(
                                  'Start',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (_gpsStatusNote != null &&
                            _manualStartVenue == null) ...<Widget>[
                          const SizedBox(height: 6),
                          Text(
                            _gpsStatusNote!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: CampusHubGlassStyle.amberText(isDark),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Google Maps–style high-contrast green turn-by-turn navigation header.
class _TurnByTurnBanner extends StatelessWidget {
  const _TurnByTurnBanner({
    required this.hasArrived,
    required this.destinationName,
    required this.step,
    required this.distanceToStepMeters,
  });

  final bool hasArrived;
  final String destinationName;
  final CampusRouteStep? step;
  final double distanceToStepMeters;

  IconData _iconForManeuver(CampusManeuverType? maneuver) {
    return switch (maneuver) {
      CampusManeuverType.turnLeft => Icons.turn_left_rounded,
      CampusManeuverType.slightLeft => Icons.turn_slight_left_rounded,
      CampusManeuverType.sharpLeft => Icons.turn_sharp_left_rounded,
      CampusManeuverType.turnRight => Icons.turn_right_rounded,
      CampusManeuverType.slightRight => Icons.turn_slight_right_rounded,
      CampusManeuverType.sharpRight => Icons.turn_sharp_right_rounded,
      CampusManeuverType.uturn => Icons.u_turn_left_rounded,
      CampusManeuverType.arrive => Icons.flag_rounded,
      _ => Icons.straight_rounded,
    };
  }

  @override
  Widget build(BuildContext context) {
    final bgColor =
        hasArrived ? const Color(0xFF0F766E) : const Color(0xFF137333);
    final headline = hasArrived
        ? 'You have arrived'
        : formatWalkingDistance(distanceToStepMeters);
    final instruction = hasArrived
        ? destinationName
        : (step?.instruction ?? 'Continue toward $destinationName');

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(20),
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                hasArrived
                    ? Icons.check_circle_rounded
                    : _iconForManeuver(step?.maneuver),
                size: 28,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    headline,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    instruction,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFE8F5E9),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickVenuePickerSheet extends StatefulWidget {
  const _QuickVenuePickerSheet({
    required this.venues,
    required this.selectedVenueId,
    required this.isDark,
    this.hintText = 'Search campus venues…',
  });

  final List<CampusVenue> venues;
  final String? selectedVenueId;
  final bool isDark;
  final String hintText;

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
              (v.altName?.toLowerCase().contains(q) ?? false) ||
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
                  hintText: widget.hintText,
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
                        venue.altName != null
                            ? '${venue.altName} · ${venue.category.toUpperCase()}'
                            : venue.category.toUpperCase(),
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
