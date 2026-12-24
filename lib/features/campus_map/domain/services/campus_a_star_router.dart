import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;

import '../models/campus_map_models.dart';

/// Average pedestrian walking speed (~4.7 km/h) used for ETA calculation.
const double kCampusWalkingSpeedMps = 1.3;

/// Great-circle distance in meters between two WGS84 points (Haversine).
double haversineDistanceMeters(MapGeoPoint a, MapGeoPoint b) {
  const earthRadiusMeters = 6371000.0;
  final p1 = a.lat * (math.pi / 180.0);
  final p2 = b.lat * (math.pi / 180.0);
  final dp = (b.lat - a.lat) * (math.pi / 180.0);
  final dl = (b.lng - a.lng) * (math.pi / 180.0);
  final sinDp = math.sin(dp * 0.5);
  final sinDl = math.sin(dl * 0.5);
  final h = sinDp * sinDp + math.cos(p1) * math.cos(p2) * sinDl * sinDl;
  return 2.0 *
      earthRadiusMeters *
      math.atan2(math.sqrt(h), math.sqrt(math.max(0.0, 1.0 - h)));
}

/// Directed adjacency entry in [CampusNavGraph].
@immutable
class CampusGraphEdge {
  const CampusGraphEdge({
    required this.toNodeId,
    required this.distanceMeters,
  });

  final String toNodeId;
  final double distanceMeters;
}

/// Undirected pedestrian routing graph parsed from `graph.json`.
///
/// Supports both:
/// - List-of-edges format: `{ "nodes": { "n1": [lat, lng] }, "edges": [{ "from", "to", "distance_m", "walkable" }] }`
/// - Adjacency-map format: `{ "nodes": { "n1": { "lat", "lng" } }, "edges": { "n1": [{ "to", "weight" }] } }`
class CampusNavGraph {
  CampusNavGraph({
    required this.nodes,
    required this.adjacency,
  });

  final Map<String, MapGeoPoint> nodes;
  final Map<String, List<CampusGraphEdge>> adjacency;

  int get nodeCount => nodes.length;

  bool get isEmpty => nodes.isEmpty || adjacency.isEmpty;

  factory CampusNavGraph.fromJson(Map<String, dynamic> json) {
    final nodes = <String, MapGeoPoint>{};
    final rawNodes = json['nodes'];
    if (rawNodes is Map<String, dynamic>) {
      for (final entry in rawNodes.entries) {
        final v = entry.value;
        if (v is List<dynamic> && v.length >= 2) {
          final lat = (v[0] as num).toDouble();
          final lng = (v[1] as num).toDouble();
          nodes[entry.key] = MapGeoPoint(lat: lat, lng: lng);
        } else if (v is Map<String, dynamic>) {
          final lat = (v['lat'] as num?)?.toDouble();
          final lng = (v['lng'] ?? v['lon']) is num
              ? ((v['lng'] ?? v['lon']) as num).toDouble()
              : null;
          if (lat != null && lng != null) {
            nodes[entry.key] = MapGeoPoint(lat: lat, lng: lng);
          }
        }
      }
    }

    final adjacency = <String, List<CampusGraphEdge>>{};
    void addUndirectedEdge(String from, String to, double? explicitDist) {
      final a = nodes[from];
      final b = nodes[to];
      if (a == null || b == null || from == to) return;
      final dist = (explicitDist != null && explicitDist > 0)
          ? explicitDist
          : haversineDistanceMeters(a, b);
      adjacency
          .putIfAbsent(from, () => <CampusGraphEdge>[])
          .add(CampusGraphEdge(toNodeId: to, distanceMeters: dist));
      adjacency
          .putIfAbsent(to, () => <CampusGraphEdge>[])
          .add(CampusGraphEdge(toNodeId: from, distanceMeters: dist));
    }

    final rawEdges = json['edges'];
    if (rawEdges is List<dynamic>) {
      for (final item in rawEdges) {
        if (item is! Map<String, dynamic>) continue;
        if (item['walkable'] == false) continue;
        final from = item['from']?.toString();
        final to = item['to']?.toString();
        if (from == null || to == null) continue;
        final dist = (item['distance_m'] ?? item['weight'] ?? item['distance'])
            as num?;
        addUndirectedEdge(from, to, dist?.toDouble());
      }
    } else if (rawEdges is Map<String, dynamic>) {
      for (final entry in rawEdges.entries) {
        final from = entry.key;
        final list = entry.value;
        if (list is! List<dynamic>) continue;
        for (final item in list) {
          if (item is! Map<String, dynamic>) continue;
          if (item['walkable'] == false) continue;
          final to = item['to']?.toString() ?? item['node']?.toString();
          if (to == null) continue;
          final dist =
              (item['distance_m'] ?? item['weight'] ?? item['distance']) as num?;
          addUndirectedEdge(from, to, dist?.toDouble());
        }
      }
    }

    return CampusNavGraph(nodes: nodes, adjacency: adjacency);
  }
}

/// Turn-by-turn pedestrian maneuver icon/category.
enum CampusManeuverType {
  depart,
  straight,
  slightLeft,
  turnLeft,
  sharpLeft,
  slightRight,
  turnRight,
  sharpRight,
  uturn,
  arrive,
}

/// A single turn-by-turn walking instruction generated from the A* polyline.
@immutable
class CampusRouteStep {
  const CampusRouteStep({
    required this.maneuver,
    required this.instruction,
    required this.location,
    required this.polylineIndex,
    required this.distanceToNextMeters,
    required this.cumulativeDistanceMeters,
    required this.bearingDegrees,
  });

  final CampusManeuverType maneuver;
  final String instruction;
  final MapGeoPoint location;
  final int polylineIndex;
  final double distanceToNextMeters;
  final double cumulativeDistanceMeters;
  final double bearingDegrees;
}

/// Snapped projection of a live GPS point onto the active route polyline.
@immutable
class RouteSnapResult {
  const RouteSnapResult({
    required this.snappedPoint,
    required this.distanceFromRouteMeters,
    required this.segmentIndex,
    required this.distanceAlongMeters,
    required this.remainingDistanceMeters,
  });

  final MapGeoPoint snappedPoint;
  final double distanceFromRouteMeters;
  final int segmentIndex;
  final double distanceAlongMeters;
  final double remainingDistanceMeters;
}

/// Initial compass bearing in degrees `[0, 360)` from [from] to [to].
double bearingBetweenDegrees(MapGeoPoint from, MapGeoPoint to) {
  final lat1 = from.lat * (math.pi / 180.0);
  final lat2 = to.lat * (math.pi / 180.0);
  final dLon = (to.lng - from.lng) * (math.pi / 180.0);
  final y = math.sin(dLon) * math.cos(lat2);
  final x = math.cos(lat1) * math.sin(lat2) -
      math.sin(lat1) * math.cos(lat2) * math.cos(dLon);
  final deg = math.atan2(y, x) * (180.0 / math.pi);
  return (deg + 360.0) % 360.0;
}

/// Signed turn delta in `[-180, 180]` from [prevBearing] to [nextBearing].
double _turnDeltaDegrees(double prevBearing, double nextBearing) {
  var diff = (nextBearing - prevBearing) % 360.0;
  if (diff > 180.0) diff -= 360.0;
  if (diff < -180.0) diff += 360.0;
  return diff;
}

String _cardinalDirection(double bearing) {
  const dirs = <String>[
    'north',
    'northeast',
    'east',
    'southeast',
    'south',
    'southwest',
    'west',
    'northwest',
  ];
  final idx = ((bearing + 22.5) ~/ 45) % 8;
  return dirs[idx];
}

/// Formats distance concisely (`45 m`, `1.2 km`).
String formatWalkingDistance(double meters) {
  if (meters < 1000) {
    return '${math.max(0, meters).round()} m';
  }
  return '${(meters / 1000.0).toStringAsFixed(1)} km';
}

/// Result returned by [CampusAStarRouter.computeRoute].
@immutable
class CampusRouteResult {
  const CampusRouteResult({
    required this.polyline,
    required this.distanceMeters,
    required this.etaMinutes,
    this.steps = const <CampusRouteStep>[],
    this.destinationName,
  });

  final List<MapGeoPoint> polyline;
  final double distanceMeters;
  final int etaMinutes;
  final List<CampusRouteStep> steps;
  final String? destinationName;

  String get formattedDistance => formatWalkingDistance(distanceMeters);

  String get formattedEta => '$etaMinutes min walk';

  /// Projects [point] onto this route polyline to compute snap distance and
  /// remaining walking distance to the destination.
  RouteSnapResult? snapPoint(MapGeoPoint point) {
    if (polyline.isEmpty) return null;
    if (polyline.length == 1) {
      final d = haversineDistanceMeters(point, polyline.first);
      return RouteSnapResult(
        snappedPoint: polyline.first,
        distanceFromRouteMeters: d,
        segmentIndex: 0,
        distanceAlongMeters: 0,
        remainingDistanceMeters: 0,
      );
    }

    var bestDist = double.infinity;
    var bestIdx = 0;
    var bestPoint = polyline.first;
    var bestAlong = 0.0;
    var cumulativeBefore = 0.0;

    for (var i = 0; i < polyline.length - 1; i++) {
      final a = polyline[i];
      final b = polyline[i + 1];
      final segLen = haversineDistanceMeters(a, b);
      final proj = _projectOntoSegment(point, a, b);
      if (proj.distanceMeters < bestDist) {
        bestDist = proj.distanceMeters;
        bestIdx = i;
        bestPoint = proj.point;
        bestAlong = cumulativeBefore + segLen * proj.t;
      }
      cumulativeBefore += segLen;
    }

    final remaining = math.max(0.0, cumulativeBefore - bestAlong);
    return RouteSnapResult(
      snappedPoint: bestPoint,
      distanceFromRouteMeters: bestDist,
      segmentIndex: bestIdx,
      distanceAlongMeters: bestAlong,
      remainingDistanceMeters: remaining,
    );
  }

  /// Returns the upcoming turn instruction and distance to it for a live user
  /// position at [distanceAlongMeters].
  ({CampusRouteStep step, double distanceToStepMeters})? nextStepForProgress(
    double distanceAlongMeters,
  ) {
    if (steps.isEmpty) return null;
    for (final step in steps) {
      if (step.maneuver == CampusManeuverType.depart && steps.length > 1) {
        if (distanceAlongMeters < 10.0) {
          return (step: step, distanceToStepMeters: step.distanceToNextMeters);
        }
        continue;
      }
      if (step.cumulativeDistanceMeters > distanceAlongMeters + 6.0 ||
          step.maneuver == CampusManeuverType.arrive) {
        return (
          step: step,
          distanceToStepMeters:
              math.max(0.0, step.cumulativeDistanceMeters - distanceAlongMeters),
        );
      }
    }
    final last = steps.last;
    return (
      step: last,
      distanceToStepMeters:
          math.max(0.0, last.cumulativeDistanceMeters - distanceAlongMeters),
    );
  }

  static ({MapGeoPoint point, double distanceMeters, double t})
      _projectOntoSegment(MapGeoPoint p, MapGeoPoint a, MapGeoPoint b) {
    final refLatRad = ((a.lat + b.lat) * 0.5) * (math.pi / 180.0);
    const mPerDegLat = 111320.0;
    final mPerDegLon = 111320.0 * math.cos(refLatRad);

    final ax = a.lng * mPerDegLon;
    final ay = a.lat * mPerDegLat;
    final bx = b.lng * mPerDegLon;
    final by = b.lat * mPerDegLat;
    final px = p.lng * mPerDegLon;
    final py = p.lat * mPerDegLat;

    final dx = bx - ax;
    final dy = by - ay;
    final lenSq = dx * dx + dy * dy;
    final t = lenSq > 1e-9
        ? (((px - ax) * dx + (py - ay) * dy) / lenSq).clamp(0.0, 1.0)
        : 0.0;
    final snapped = MapGeoPoint(
      lat: a.lat + (b.lat - a.lat) * t,
      lng: a.lng + (b.lng - a.lng) * t,
    );
    return (
      point: snapped,
      distanceMeters: haversineDistanceMeters(p, snapped),
      t: t,
    );
  }
}

/// Pure-Dart A* pedestrian router operating completely offline on [CampusNavGraph].
class CampusAStarRouter {
  CampusAStarRouter({required this.graph});

  final CampusNavGraph graph;

  /// Returns the closest connected graph node ID to [point].
  String? findNearestConnectedNode(
    MapGeoPoint point, {
    Set<String>? restrictedTo,
  }) {
    String? bestId;
    var bestDist = double.infinity;

    final iterable = restrictedTo ?? graph.adjacency.keys;
    for (final id in iterable) {
      final node = graph.nodes[id];
      if (node == null) continue;
      final edges = graph.adjacency[id];
      if (edges == null || edges.isEmpty) continue;
      final d = haversineDistanceMeters(point, node);
      if (d < bestDist) {
        bestDist = d;
        bestId = id;
      }
    }
    return bestId;
  }

  /// Computes the shortest pedestrian route from [start] to [destination].
  ///
  /// Uses [destinationNodeId] directly when valid and connected; otherwise
  /// snaps to the nearest reachable graph node.
  CampusRouteResult? computeRoute({
    required MapGeoPoint start,
    required MapGeoPoint destination,
    String? destinationNodeId,
    String? destinationName,
  }) {
    if (graph.isEmpty) return null;

    var startNodeId = findNearestConnectedNode(start);
    if (startNodeId == null) return null;

    var goalNodeId = (destinationNodeId != null &&
            graph.nodes.containsKey(destinationNodeId) &&
            (graph.adjacency[destinationNodeId]?.isNotEmpty ?? false))
        ? destinationNodeId
        : findNearestConnectedNode(destination);
    if (goalNodeId == null) return null;

    var pathIds = _runAStar(startNodeId, goalNodeId);

    // If start and goal sit in disconnected components, fall back to the
    // nearest node to `start` that IS reachable from `goal`.
    if (pathIds == null) {
      final reachableFromGoal = _reachableNodes(goalNodeId);
      final bridgedStart = findNearestConnectedNode(
        start,
        restrictedTo: reachableFromGoal,
      );
      if (bridgedStart != null) {
        startNodeId = bridgedStart;
        pathIds = _runAStar(startNodeId, goalNodeId);
      }
    }

    if (pathIds == null || pathIds.isEmpty) return null;

    final polyline = <MapGeoPoint>[
      start,
      for (final id in pathIds) graph.nodes[id]!,
      destination,
    ];

    var totalMeters = 0.0;
    for (var i = 1; i < polyline.length; i++) {
      totalMeters += haversineDistanceMeters(polyline[i - 1], polyline[i]);
    }

    final etaMinutes =
        math.max(1, (totalMeters / kCampusWalkingSpeedMps / 60.0).ceil());
    final steps = _buildTurnByTurnSteps(
      polyline: polyline,
      totalMeters: totalMeters,
      destinationName: destinationName,
    );

    return CampusRouteResult(
      polyline: polyline,
      distanceMeters: totalMeters,
      etaMinutes: etaMinutes,
      steps: steps,
      destinationName: destinationName,
    );
  }

  List<CampusRouteStep> _buildTurnByTurnSteps({
    required List<MapGeoPoint> polyline,
    required double totalMeters,
    String? destinationName,
  }) {
    if (polyline.length < 2) return const <CampusRouteStep>[];

    // Build cumulative distance array along polyline.
    final cumulative = <double>[0.0];
    for (var i = 1; i < polyline.length; i++) {
      cumulative.add(
        cumulative.last + haversineDistanceMeters(polyline[i - 1], polyline[i]),
      );
    }

    // Simplify consecutive ultra-short jitter points (< 8 m) when computing turns.
    final anchorIndices = <int>[0];
    for (var i = 1; i < polyline.length - 1; i++) {
      final segDist = haversineDistanceMeters(
        polyline[anchorIndices.last],
        polyline[i],
      );
      if (segDist >= 8.0) {
        anchorIndices.add(i);
      }
    }
    if (anchorIndices.last != polyline.length - 1) {
      anchorIndices.add(polyline.length - 1);
    }

    final initialBearing = bearingBetweenDegrees(
      polyline[anchorIndices.first],
      polyline[anchorIndices.length > 1 ? anchorIndices[1] : 1],
    );
    final rawSteps = <CampusRouteStep>[
      CampusRouteStep(
        maneuver: CampusManeuverType.depart,
        instruction:
            'Head ${_cardinalDirection(initialBearing)}${destinationName != null ? ' toward $destinationName' : ''}',
        location: polyline.first,
        polylineIndex: 0,
        distanceToNextMeters: totalMeters,
        cumulativeDistanceMeters: 0.0,
        bearingDegrees: initialBearing,
      ),
    ];

    for (var k = 1; k < anchorIndices.length - 1; k++) {
      final prevPt = polyline[anchorIndices[k - 1]];
      final currPt = polyline[anchorIndices[k]];
      final nextPt = polyline[anchorIndices[k + 1]];
      final inBearing = bearingBetweenDegrees(prevPt, currPt);
      final outBearing = bearingBetweenDegrees(currPt, nextPt);
      final delta = _turnDeltaDegrees(inBearing, outBearing);
      final absDelta = delta.abs();

      // Skip negligible curves to keep instructions Google-Maps clean.
      if (absDelta < 24.0) continue;

      final (CampusManeuverType maneuver, String verb) = absDelta >= 140.0
          ? (CampusManeuverType.uturn, 'Make a U-turn')
          : absDelta >= 110.0
              ? (
                  delta > 0
                      ? CampusManeuverType.sharpRight
                      : CampusManeuverType.sharpLeft,
                  delta > 0 ? 'Sharp right' : 'Sharp left',
                )
              : absDelta >= 48.0
                  ? (
                      delta > 0
                          ? CampusManeuverType.turnRight
                          : CampusManeuverType.turnLeft,
                      delta > 0 ? 'Turn right' : 'Turn left',
                    )
                  : (
                      delta > 0
                          ? CampusManeuverType.slightRight
                          : CampusManeuverType.slightLeft,
                      delta > 0 ? 'Keep right' : 'Keep left',
                    );

      final idx = anchorIndices[k];
      final cumDist = cumulative[idx];
      // Avoid duplicate turns clustered within 12 m.
      if (cumDist - rawSteps.last.cumulativeDistanceMeters < 12.0 &&
          rawSteps.last.maneuver != CampusManeuverType.depart) {
        continue;
      }

      rawSteps.add(
        CampusRouteStep(
          maneuver: maneuver,
          instruction: verb,
          location: currPt,
          polylineIndex: idx,
          distanceToNextMeters: 0.0,
          cumulativeDistanceMeters: cumDist,
          bearingDegrees: outBearing,
        ),
      );
    }

    rawSteps.add(
      CampusRouteStep(
        maneuver: CampusManeuverType.arrive,
        instruction: destinationName != null
            ? 'Arrive at $destinationName'
            : 'Arrive at destination',
        location: polyline.last,
        polylineIndex: polyline.length - 1,
        distanceToNextMeters: 0.0,
        cumulativeDistanceMeters: totalMeters,
        bearingDegrees: initialBearing,
      ),
    );

    // Backfill `distanceToNextMeters` for each step.
    final resolved = <CampusRouteStep>[];
    for (var i = 0; i < rawSteps.length; i++) {
      final step = rawSteps[i];
      final distNext = i < rawSteps.length - 1
          ? math.max(
              0.0,
              rawSteps[i + 1].cumulativeDistanceMeters -
                  step.cumulativeDistanceMeters,
            )
          : 0.0;
      resolved.add(
        CampusRouteStep(
          maneuver: step.maneuver,
          instruction: step.instruction,
          location: step.location,
          polylineIndex: step.polylineIndex,
          distanceToNextMeters: distNext,
          cumulativeDistanceMeters: step.cumulativeDistanceMeters,
          bearingDegrees: step.bearingDegrees,
        ),
      );
    }
    return resolved;
  }

  List<String>? _runAStar(String startId, String goalId) {
    if (startId == goalId) return <String>[startId];
    final goalPoint = graph.nodes[goalId]!;

    final openHeap = _MinHeap();
    final gScore = <String, double>{startId: 0.0};
    final cameFrom = <String, String>{};
    final closed = <String>{};

    openHeap.push(
      startId,
      haversineDistanceMeters(graph.nodes[startId]!, goalPoint),
    );

    while (openHeap.isNotEmpty) {
      final current = openHeap.pop();
      if (current == goalId) {
        final path = <String>[current];
        var cursor = current;
        while (cameFrom.containsKey(cursor)) {
          cursor = cameFrom[cursor]!;
          path.add(cursor);
        }
        return path.reversed.toList(growable: false);
      }
      if (!closed.add(current)) continue;

      final currentG = gScore[current]!;
      final edges = graph.adjacency[current];
      if (edges == null) continue;

      for (final edge in edges) {
        final neighbor = edge.toNodeId;
        if (closed.contains(neighbor)) continue;

        final tentativeG = currentG + edge.distanceMeters;
        final existingG = gScore[neighbor];
        if (existingG == null || tentativeG < existingG) {
          cameFrom[neighbor] = current;
          gScore[neighbor] = tentativeG;
          final f = tentativeG +
              haversineDistanceMeters(graph.nodes[neighbor]!, goalPoint);
          openHeap.push(neighbor, f);
        }
      }
    }

    return null;
  }

  Set<String> _reachableNodes(String originId) {
    final visited = <String>{originId};
    final stack = <String>[originId];
    while (stack.isNotEmpty) {
      final node = stack.removeLast();
      final edges = graph.adjacency[node];
      if (edges == null) continue;
      for (final edge in edges) {
        if (visited.add(edge.toNodeId)) {
          stack.add(edge.toNodeId);
        }
      }
    }
    return visited;
  }
}

class _HeapNode {
  const _HeapNode(this.id, this.score);
  final String id;
  final double score;
}

class _MinHeap {
  final List<_HeapNode> _data = <_HeapNode>[];

  bool get isNotEmpty => _data.isNotEmpty;

  void push(String id, double score) {
    _data.add(_HeapNode(id, score));
    _siftUp(_data.length - 1);
  }

  String pop() {
    final top = _data.first.id;
    final last = _data.removeLast();
    if (_data.isNotEmpty) {
      _data[0] = last;
      _siftDown(0);
    }
    return top;
  }

  void _siftUp(int index) {
    var i = index;
    while (i > 0) {
      final parent = (i - 1) >> 1;
      if (_data[i].score >= _data[parent].score) break;
      final tmp = _data[i];
      _data[i] = _data[parent];
      _data[parent] = tmp;
      i = parent;
    }
  }

  void _siftDown(int index) {
    var i = index;
    final n = _data.length;
    while (true) {
      final left = (i << 1) + 1;
      final right = left + 1;
      var smallest = i;
      if (left < n && _data[left].score < _data[smallest].score) {
        smallest = left;
      }
      if (right < n && _data[right].score < _data[smallest].score) {
        smallest = right;
      }
      if (smallest == i) break;
      final tmp = _data[i];
      _data[i] = _data[smallest];
      _data[smallest] = tmp;
      i = smallest;
    }
  }
}
