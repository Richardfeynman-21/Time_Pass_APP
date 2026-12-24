import 'dart:async' show unawaited;

import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/campus_map_style_builder.dart';
import '../../domain/models/campus_map_models.dart';
import 'campus_venue_labels_layer.dart';

/// Pure MapLibre GPU map renderer backed exclusively by local files stored
/// inside [LocalMapManifest.activeDirPath].
///
/// Renders via native Flutter Texture (`maplibre ^0.4.1`) with smooth 3D camera
/// pitch, rotation, pinch-zoom, and hardware-accelerated `fill-extrusion`
/// buildings.
class CampusMapViewport extends StatefulWidget {
  const CampusMapViewport({
    super.key,
    required this.manifest,
    this.venues = const <CampusVenue>[],
    this.highlightedVenue,
    this.routePoints = const <MapGeoPoint>[],
    this.userLocation,
    this.userHeadingDegrees,
    this.isSimulatedStart = false,
    this.is3dEnabled = true,
    this.interactive = true,
    this.showLabels = true,
    this.initialZoom,
    this.topSafeInset = 82.0,
    this.bottomSafeInset = 104.0,
    this.onUserPanGesture,
  });

  final LocalMapManifest manifest;
  final List<CampusVenue> venues;
  final CampusVenue? highlightedVenue;
  final List<MapGeoPoint> routePoints;
  final MapGeoPoint? userLocation;
  final double? userHeadingDegrees;
  final bool isSimulatedStart;
  final bool is3dEnabled;
  final bool interactive;
  final bool showLabels;
  final double? initialZoom;
  final double topSafeInset;
  final double bottomSafeInset;
  final VoidCallback? onUserPanGesture;

  @override
  State<CampusMapViewport> createState() => CampusMapViewportState();
}

class CampusMapViewportState extends State<CampusMapViewport> {
  MapController? _controller;
  String? _styleJson;
  bool _hasNativeTextLabels = false;
  bool? _styleIsDark;
  String? _styleVenueId;
  int? _styleVersion;
  bool _buildingStyle = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureStyleBuilt();
  }

  @override
  void didUpdateWidget(covariant CampusMapViewport oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.manifest.version != widget.manifest.version ||
        oldWidget.manifest.activeDirPath != widget.manifest.activeDirPath ||
        oldWidget.highlightedVenue?.venueId !=
            widget.highlightedVenue?.venueId) {
      _ensureStyleBuilt(force: true);
    }
    if (oldWidget.is3dEnabled != widget.is3dEnabled) {
      unawaited(setPitchEnabled(widget.is3dEnabled));
    }
    if (oldWidget.highlightedVenue?.venueId !=
            widget.highlightedVenue?.venueId &&
        widget.highlightedVenue != null) {
      unawaited(focusVenue(widget.highlightedVenue!));
    }
  }

  void _ensureStyleBuilt({bool force = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final venueId = widget.highlightedVenue?.venueId;
    final version = widget.manifest.version;
    if (!force &&
        _styleJson != null &&
        _styleIsDark == isDark &&
        _styleVenueId == venueId &&
        _styleVersion == version) {
      return;
    }
    if (_buildingStyle && !force) return;
    _buildingStyle = true;
    _styleIsDark = isDark;
    _styleVenueId = venueId;
    _styleVersion = version;

    unawaited(
      CampusMapStyleBuilder.buildStyleJson(
        manifest: widget.manifest,
        isDark: isDark,
        highlightedVenue: widget.highlightedVenue,
      ).then((json) {
        if (!mounted) return;
        setState(() {
          _styleJson = json;
          _hasNativeTextLabels =
              CampusMapStyleBuilder.styleHasNativeTextLabels(json);
          _buildingStyle = false;
        });
      }).catchError((_) {
        if (!mounted) return;
        setState(() => _buildingStyle = false);
      }),
    );
  }

  Future<void> focusVenue(CampusVenue venue) async {
    final controller = _controller;
    if (controller == null) return;
    await controller.animateCamera(
      CameraUpdate.position(
        center: Geographic(lon: venue.lng, lat: venue.lat),
        zoom: 17.2,
        pitch: widget.is3dEnabled ? 48.0 : 0.0,
      ),
    );
  }

  /// Moves camera into a Google Maps–style 3D chase view locked onto the user.
  Future<void> followUser(
    MapGeoPoint point, {
    double? bearingDegrees,
  }) async {
    final controller = _controller;
    if (controller == null) return;
    await controller.animateCamera(
      CameraUpdate.position(
        center: Geographic(lon: point.lng, lat: point.lat),
        zoom: 18.2,
        pitch: widget.is3dEnabled ? 54.0 : 0.0,
        bearing: bearingDegrees,
      ),
    );
  }

  Future<void> fitRoute(List<MapGeoPoint> points) async {
    final controller = _controller;
    if (controller == null || points.length < 2) return;
    final geoPoints = points
        .map((p) => Geographic(lon: p.lng, lat: p.lat))
        .toList(growable: false);
    await controller.animateCamera(
      CameraUpdate.points(
        geoPoints,
        padding: EdgeInsets.fromLTRB(
          48,
          widget.topSafeInset + 36,
          48,
          widget.bottomSafeInset + 72,
        ),
        maxZoom: 18.0,
        pitch: widget.is3dEnabled ? 38.0 : 0.0,
      ),
    );
  }

  Future<void> recenter() async {
    if (widget.routePoints.length >= 2) {
      await fitRoute(widget.routePoints);
      return;
    }
    final controller = _controller;
    if (controller == null) return;
    final venue = widget.highlightedVenue;
    final targetLat =
        venue?.lat ?? widget.userLocation?.lat ?? widget.manifest.center.lat;
    final targetLng =
        venue?.lng ?? widget.userLocation?.lng ?? widget.manifest.center.lng;
    await controller.animateCamera(
      CameraUpdate.position(
        center: Geographic(lon: targetLng, lat: targetLat),
        zoom: venue != null ? 17.0 : 16.0,
        pitch: widget.is3dEnabled ? 48.0 : 0.0,
        bearing: 0.0,
      ),
    );
  }

  Future<void> setPitchEnabled(bool enabled) async {
    final controller = _controller;
    if (controller == null) return;
    final venue = widget.highlightedVenue;
    await controller.animateCamera(
      CameraUpdate.position(
        center: Geographic(
          lon: venue?.lng ?? widget.manifest.center.lng,
          lat: venue?.lat ?? widget.manifest.center.lat,
        ),
        zoom: venue != null ? 17.0 : 16.0,
        pitch: enabled ? 48.0 : 0.0,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final styleJson = _styleJson;
    if (styleJson == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final bounds = widget.manifest.bounds;
    final initLat = widget.highlightedVenue?.lat ?? widget.manifest.center.lat;
    final initLng = widget.highlightedVenue?.lng ?? widget.manifest.center.lng;
    const pad = 0.004;

    final map = MapLibreMap(
      key: ValueKey<String>(
        '${widget.manifest.bundleId}_v${widget.manifest.version}_${_styleIsDark == true ? 'dark' : 'light'}_${widget.interactive ? 'live' : 'mini'}',
      ),
      options: MapOptions(
        style: MapStyle.json(styleJson),
        initCamera: CameraUpdate.position(
          center: Geographic(lon: initLng, lat: initLat),
          zoom: widget.initialZoom ??
              (widget.highlightedVenue != null ? 17.0 : 16.0),
          pitch: widget.is3dEnabled ? (widget.interactive ? 48.0 : 38.0) : 0.0,
        ),
        minZoom: 13.5,
        maxZoom: 20.0,
        maxPitch: 60.0,
        maxBounds: GeoBox(
          west: bounds.west - pad,
          south: bounds.south - pad,
          east: bounds.east + pad,
          north: bounds.north + pad,
        ),
        localIdeographFontFamily: 'sans-serif',
      ),
      onMapCreated: (controller) {
        _controller = controller;
      },
      onCameraMoveStart: widget.interactive
          ? (event) {
              if (event.reason == CameraChangeReason.gesture) {
                widget.onUserPanGesture?.call();
              }
            }
          : null,
      layers: <Layer>[
        if (widget.routePoints.length >= 2) ...<Layer>[
          PolylineLayer(
            id: 'active-route-halo',
            polylines: <Feature<LineString>>[
              Feature<LineString>(
                geometry: LineString.from(
                  widget.routePoints
                      .map((p) => Geographic(lon: p.lng, lat: p.lat))
                      .toList(growable: false),
                ),
              ),
            ],
            color: Expression.literal(
              _styleIsDark == true
                  ? const Color(0xFF0F172A)
                  : Colors.white,
            ),
            opacity: const Expression.literal(0.95),
            width: const Expression.literal(10.0),
          ),
          PolylineLayer(
            id: 'active-route-line',
            polylines: <Feature<LineString>>[
              Feature<LineString>(
                geometry: LineString.from(
                  widget.routePoints
                      .map((p) => Geographic(lon: p.lng, lat: p.lat))
                      .toList(growable: false),
                ),
              ),
            ],
            color: const Expression.literal(Color(0xFF1A73E8)),
            opacity: const Expression.literal(1.0),
            width: const Expression.literal(5.5),
          ),
        ],
        if (widget.userLocation != null) ...<Layer>[
          // Outer soft GPS accuracy halo (Google Maps style).
          CircleLayer(
            id: 'user-location-halo',
            points: <Feature<Point>>[
              Feature<Point>(
                geometry: Point(
                  Geographic(
                    lon: widget.userLocation!.lng,
                    lat: widget.userLocation!.lat,
                  ),
                ),
              ),
            ],
            radius: const Expression.literal(18.0),
            color: Expression.literal(
              widget.isSimulatedStart
                  ? const Color(0xFF0D9488)
                  : const Color(0xFF1A73E8),
            ),
            opacity: const Expression.literal(0.20),
          ),
          CircleLayer(
            id: 'user-location-dot',
            points: <Feature<Point>>[
              Feature<Point>(
                geometry: Point(
                  Geographic(
                    lon: widget.userLocation!.lng,
                    lat: widget.userLocation!.lat,
                  ),
                ),
              ),
            ],
            radius: const Expression.literal(8.0),
            color: Expression.literal(
              widget.isSimulatedStart
                  ? const Color(0xFF0D9488)
                  : const Color(0xFF1A73E8),
            ),
            strokeWidth: const Expression.literal(3.0),
            strokeColor: const Expression.literal(Colors.white),
          ),
        ],
      ],
      children: <Widget>[
        if (widget.showLabels &&
            !_hasNativeTextLabels &&
            widget.venues.isNotEmpty)
          CampusVenueLabelsLayer(
            venues: widget.venues,
            isDark: _styleIsDark ??
                (Theme.of(context).brightness == Brightness.dark),
            highlightedVenueId: widget.highlightedVenue?.venueId,
            topSafeInset: widget.topSafeInset,
            bottomSafeInset: widget.bottomSafeInset,
          ),
      ],
    );

    if (!widget.interactive) {
      return IgnorePointer(child: map);
    }
    return map;
  }
}
