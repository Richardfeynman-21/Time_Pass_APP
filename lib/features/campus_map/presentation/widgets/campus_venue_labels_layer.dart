import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/campus_map_models.dart';

/// A single positioned, collision-checked campus venue label.
@immutable
class PlacedVenueLabel {
  const PlacedVenueLabel({
    required this.venue,
    required this.anchor,
    required this.rect,
    required this.isHighlighted,
  });

  final CampusVenue venue;
  final Offset anchor;
  final Rect rect;
  final bool isHighlighted;
}

/// Pure collision-avoidance selector shared between [CampusVenueLabelsLayer]
/// and unit tests.
///
/// Rules:
/// 1. Deduplicates identical venue names (case-insensitive).
/// 2. Always tries the highlighted destination venue first so it wins overlaps.
/// 3. Sorts remaining venues by ascending [CampusVenue.priority] (`1` = highest
///    landmark priority), then shorter name first for cleaner map density.
/// 4. Filters out labels that fall outside the safe viewport bounds or whose
///    padded bounding box intersects any already-placed label.
@visibleForTesting
List<PlacedVenueLabel> layoutNonOverlappingVenueLabels({
  required List<CampusVenue> venues,
  required List<Offset> screenPoints,
  required Size viewportSize,
  required double zoom,
  required Size Function(CampusVenue venue, bool isHighlighted) measureSize,
  String? highlightedVenueId,
  double topSafeInset = 82.0,
  double bottomSafeInset = 104.0,
  double horizontalMargin = 12.0,
  double collisionPaddingX = 8.0,
  double collisionPaddingY = 6.0,
  int maxLabels = 26,
}) {
  if (venues.isEmpty ||
      venues.length != screenPoints.length ||
      viewportSize.width <= 0 ||
      viewportSize.height <= 0) {
    return const <PlacedVenueLabel>[];
  }

  final maxAllowedPriority = _maxPriorityForZoom(zoom);
  final seenNames = <String>{};
  final candidates = <int>[];

  for (var i = 0; i < venues.length; i++) {
    final venue = venues[i];
    final name = venue.name.trim();
    if (name.isEmpty) continue;

    final isHighlighted =
        highlightedVenueId != null && venue.venueId == highlightedVenueId;
    if (!isHighlighted && venue.priority > maxAllowedPriority) {
      continue;
    }

    final pt = screenPoints[i];
    if (!pt.dx.isFinite || !pt.dy.isFinite) continue;
    // Quick viewport pre-cull before sorting/measuring.
    if (pt.dx < -40 ||
        pt.dx > viewportSize.width + 40 ||
        pt.dy < topSafeInset - 24 ||
        pt.dy > viewportSize.height - bottomSafeInset + 24) {
      continue;
    }

    candidates.add(i);
  }

  candidates.sort((a, b) {
    final va = venues[a];
    final vb = venues[b];
    final ha = highlightedVenueId != null && va.venueId == highlightedVenueId;
    final hb = highlightedVenueId != null && vb.venueId == highlightedVenueId;
    if (ha != hb) return ha ? -1 : 1;

    final pa = va.priority <= 0 ? 99 : va.priority;
    final pb = vb.priority <= 0 ? 99 : vb.priority;
    if (pa != pb) return pa.compareTo(pb);

    return va.name.length.compareTo(vb.name.length);
  });

  final placed = <PlacedVenueLabel>[];
  final occupiedRects = <Rect>[];

  for (final idx in candidates) {
    if (placed.length >= maxLabels) break;

    final venue = venues[idx];
    final isHighlighted =
        highlightedVenueId != null && venue.venueId == highlightedVenueId;
    final normalizedName = venue.name.trim().toLowerCase();
    if (!isHighlighted && seenNames.contains(normalizedName)) {
      continue;
    }

    final pt = screenPoints[idx];
    final labelSize = measureSize(venue, isHighlighted);
    final rawRect = Rect.fromLTWH(
      pt.dx - labelSize.width * 0.5,
      pt.dy - labelSize.height - (isHighlighted ? 6.0 : 4.0),
      labelSize.width,
      labelSize.height,
    );

    // Reject labels clipped by edges, search bar, or bottom summary card.
    if (rawRect.left < horizontalMargin ||
        rawRect.right > viewportSize.width - horizontalMargin ||
        rawRect.top < topSafeInset ||
        rawRect.bottom > viewportSize.height - bottomSafeInset) {
      continue;
    }

    final paddedRect = Rect.fromLTRB(
      rawRect.left - collisionPaddingX,
      rawRect.top - collisionPaddingY,
      rawRect.right + collisionPaddingX,
      rawRect.bottom + collisionPaddingY,
    );

    var overlaps = false;
    for (final existing in occupiedRects) {
      if (paddedRect.overlaps(existing)) {
        overlaps = true;
        break;
      }
    }
    if (overlaps) continue;

    seenNames.add(normalizedName);
    occupiedRects.add(paddedRect);
    placed.add(
      PlacedVenueLabel(
        venue: venue,
        anchor: pt,
        rect: rawRect,
        isHighlighted: isHighlighted,
      ),
    );
  }

  return placed;
}

int _maxPriorityForZoom(double zoom) {
  if (zoom < 14.8) return 1;
  if (zoom < 15.8) return 2;
  if (zoom < 16.6) return 3;
  if (zoom < 17.4) return 4;
  if (zoom < 18.2) return 5;
  return 6;
}

/// Offline, GPU-synced Flutter label overlay for [MapLibreMap.children].
///
/// Uses [MapController.toScreenLocations] synchronously on every camera frame
/// so labels stay locked to buildings during 3D pitch, rotation, and zoom —
/// without requiring remote font glyphs or risking overlapping text.
class CampusVenueLabelsLayer extends StatefulWidget {
  const CampusVenueLabelsLayer({
    super.key,
    required this.venues,
    required this.isDark,
    this.highlightedVenueId,
    this.topSafeInset = 82.0,
    this.bottomSafeInset = 104.0,
  });

  final List<CampusVenue> venues;
  final bool isDark;
  final String? highlightedVenueId;
  final double topSafeInset;
  final double bottomSafeInset;

  @override
  State<CampusVenueLabelsLayer> createState() => _CampusVenueLabelsLayerState();
}

class _CampusVenueLabelsLayerState extends State<CampusVenueLabelsLayer> {
  static const double _maxLabelWidth = 148.0;
  static const double _dotDiameter = 6.0;
  static const double _highlightedDotDiameter = 12.0;

  final Map<String, Size> _sizeCache = <String, Size>{};
  List<Geographic> _cachedPoints = const <Geographic>[];

  @override
  void initState() {
    super.initState();
    _rebuildPoints();
  }

  @override
  void didUpdateWidget(covariant CampusVenueLabelsLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.venues, widget.venues) ||
        oldWidget.venues.length != widget.venues.length) {
      _rebuildPoints();
      _sizeCache.clear();
    }
    if (oldWidget.isDark != widget.isDark) {
      _sizeCache.clear();
    }
  }

  void _rebuildPoints() {
    _cachedPoints = widget.venues
        .map((v) => Geographic(lon: v.lng, lat: v.lat))
        .toList(growable: false);
  }

  Size _measureLabel(CampusVenue venue, bool isHighlighted) {
    final key = '${isHighlighted ? 'H' : 'N'}:${venue.name}';
    final cached = _sizeCache[key];
    if (cached != null) return cached;

    final style = isHighlighted
        ? const TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            height: 1.15,
          )
        : const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            height: 1.15,
          );

    final tp = TextPainter(
      text: TextSpan(text: venue.name.trim(), style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: isHighlighted ? 168.0 : _maxLabelWidth);

    final size = isHighlighted
        ? Size((tp.width + 18.0).ceilToDouble(), (tp.height + 8.0).ceilToDouble())
        : Size((tp.width + 6.0).ceilToDouble(), (tp.height + 2.0).ceilToDouble());
    tp.dispose();
    _sizeCache[key] = size;
    return size;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.venues.isEmpty) return const SizedBox.shrink();

    final controller = MapController.maybeOf(context);
    final camera = CameraPosition.maybeOf(context);
    if (controller == null || camera == null) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewportSize = Size(
            constraints.maxWidth,
            constraints.maxHeight,
          );
          final screenPoints = controller.toScreenLocations(_cachedPoints);
          final placed = layoutNonOverlappingVenueLabels(
            venues: widget.venues,
            screenPoints: screenPoints,
            viewportSize: viewportSize,
            zoom: camera.zoom,
            measureSize: _measureLabel,
            highlightedVenueId: widget.highlightedVenueId,
            topSafeInset: widget.topSafeInset,
            bottomSafeInset: widget.bottomSafeInset,
          );

          final haloColor = widget.isDark
              ? const Color(0xFF0B0E14)
              : const Color(0xFFF8FAFC);
          final inkColor = widget.isDark
              ? const Color(0xFFF1F5F9)
              : const Color(0xFF0F172A);
          final dotColor = widget.isDark
              ? const Color(0xFF38BDF8)
              : const Color(0xFF334155);

          return Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              for (final item in placed) ...<Widget>[
                // Tiny crisp anchor dot directly over the venue coordinate.
                Positioned(
                  left: item.anchor.dx -
                      (item.isHighlighted
                              ? _highlightedDotDiameter
                              : _dotDiameter) *
                          0.5,
                  top: item.anchor.dy -
                      (item.isHighlighted
                              ? _highlightedDotDiameter
                              : _dotDiameter) *
                          0.5,
                  child: Container(
                    width: item.isHighlighted
                        ? _highlightedDotDiameter
                        : _dotDiameter,
                    height: item.isHighlighted
                        ? _highlightedDotDiameter
                        : _dotDiameter,
                    decoration: BoxDecoration(
                      color: item.isHighlighted
                          ? const Color(0xFFE5232F)
                          : dotColor,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white,
                        width: item.isHighlighted ? 2.2 : 1.1,
                      ),
                      boxShadow: item.isHighlighted
                          ? const <BoxShadow>[
                              BoxShadow(
                                color: Color(0x55E5232F),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ]
                          : null,
                    ),
                  ),
                ),
                // Collision-free label placed cleanly above the anchor dot.
                Positioned(
                  left: item.rect.left,
                  top: item.rect.top,
                  width: item.rect.width,
                  height: item.rect.height,
                  child: item.isHighlighted
                      ? _HighlightedLabelPill(
                          name: item.venue.name,
                          isDark: widget.isDark,
                        )
                      : _HaloedVenueText(
                          name: item.venue.name,
                          inkColor: inkColor,
                          haloColor: haloColor,
                        ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _HaloedVenueText extends StatelessWidget {
  const _HaloedVenueText({
    required this.name,
    required this.inkColor,
    required this.haloColor,
  });

  final String name;
  final Color inkColor;
  final Color haloColor;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Text(
        name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          height: 1.15,
          color: inkColor,
          shadows: <Shadow>[
            Shadow(color: haloColor, offset: const Offset(-1, -1), blurRadius: 1.5),
            Shadow(color: haloColor, offset: const Offset(1, -1), blurRadius: 1.5),
            Shadow(color: haloColor, offset: const Offset(-1, 1), blurRadius: 1.5),
            Shadow(color: haloColor, offset: const Offset(1, 1), blurRadius: 1.5),
            Shadow(color: haloColor, blurRadius: 3.0),
          ],
        ),
      ),
    );
  }
}

class _HighlightedLabelPill extends StatelessWidget {
  const _HighlightedLabelPill({
    required this.name,
    required this.isDark,
  });

  final String name;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF141821) : Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: const Color(0xFFE5232F).withValues(alpha: 0.75),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.16),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Center(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              height: 1.15,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
        ),
      ),
    );
  }
}
