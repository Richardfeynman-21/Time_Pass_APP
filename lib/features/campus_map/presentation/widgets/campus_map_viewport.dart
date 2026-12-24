import 'dart:async' show unawaited;

import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/campus_map_style_builder.dart';
import '../../domain/models/campus_map_models.dart';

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
    this.highlightedVenue,
    this.is3dEnabled = true,
  });

  final LocalMapManifest manifest;
  final CampusVenue? highlightedVenue;
  final bool is3dEnabled;

  @override
  State<CampusMapViewport> createState() => CampusMapViewportState();
}

class CampusMapViewportState extends State<CampusMapViewport> {
  MapController? _controller;
  String? _styleJson;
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

  Future<void> recenter() async {
    final controller = _controller;
    if (controller == null) return;
    final venue = widget.highlightedVenue;
    final targetLat = venue?.lat ?? widget.manifest.center.lat;
    final targetLng = venue?.lng ?? widget.manifest.center.lng;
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

    return MapLibreMap(
      key: ValueKey<String>(
        '${widget.manifest.bundleId}_v${widget.manifest.version}_${_styleIsDark == true ? 'dark' : 'light'}',
      ),
      options: MapOptions(
        style: MapStyle.json(styleJson),
        initCamera: CameraUpdate.position(
          center: Geographic(lon: initLng, lat: initLat),
          zoom: widget.highlightedVenue != null ? 17.0 : 16.0,
          pitch: widget.is3dEnabled ? 48.0 : 0.0,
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
    );
  }
}
