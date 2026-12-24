import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/campus_map/domain/models/campus_map_models.dart';
import 'package:trashly/features/campus_map/domain/services/campus_a_star_router.dart';

void main() {
  group('CampusAStarRouter', () {
    test('parses list-of-edges graph.json and finds shortest walkable path', () {
      final graph = CampusNavGraph.fromJson(<String, dynamic>{
        'meta': <String, dynamic>{'name': 'NITW'},
        'nodes': <String, dynamic>{
          'n1': <double>[17.9840, 79.5300],
          'n2': <double>[17.9845, 79.5300],
          'n3': <double>[17.9845, 79.5310],
          'n4': <double>[17.9840, 79.5310],
        },
        'edges': <Map<String, dynamic>>[
          // Short direct path (walkable, oneway for vehicles still walkable both ways).
          <String, dynamic>{
            'from': 'n1',
            'to': 'n2',
            'distance_m': 55.0,
            'walkable': true,
            'oneway': true,
          },
          <String, dynamic>{
            'from': 'n2',
            'to': 'n3',
            'distance_m': 105.0,
            'walkable': true,
          },
          // Non-walkable shortcut should be ignored.
          <String, dynamic>{
            'from': 'n1',
            'to': 'n3',
            'distance_m': 10.0,
            'walkable': false,
          },
          // Longer alternate path.
          <String, dynamic>{
            'from': 'n1',
            'to': 'n4',
            'distance_m': 300.0,
            'walkable': true,
          },
          <String, dynamic>{
            'from': 'n4',
            'to': 'n3',
            'distance_m': 300.0,
            'walkable': true,
          },
        ],
      });

      final router = CampusAStarRouter(graph: graph);
      final route = router.computeRoute(
        start: const MapGeoPoint(lat: 17.9840, lng: 79.5300),
        destination: const MapGeoPoint(lat: 17.9845, lng: 79.5310),
        destinationNodeId: 'n3',
      );

      expect(route, isNotNull);
      expect(route!.polyline.length, 5); // start + n1 + n2 + n3 + dest
      expect(route.distanceMeters, lessThan(250.0));
      expect(route.etaMinutes, greaterThanOrEqualTo(1));
      expect(route.formattedEta, contains('min walk'));

      // Reverse direction over oneway edge must also succeed for pedestrians.
      final reverse = router.computeRoute(
        start: const MapGeoPoint(lat: 17.9845, lng: 79.5310),
        destination: const MapGeoPoint(lat: 17.9840, lng: 79.5300),
        destinationNodeId: 'n1',
      );
      expect(reverse, isNotNull);
      expect(reverse!.distanceMeters, lessThan(250.0));
    });

    test('bridges disconnected island by picking nearest reachable node', () {
      final graph = CampusNavGraph.fromJson(<String, dynamic>{
        'nodes': <String, dynamic>{
          'a1': <double>[17.9840, 79.5300],
          'a2': <double>[17.9841, 79.5301],
          'b1': <double>[17.9850, 79.5320],
          'b2': <double>[17.9852, 79.5322],
        },
        'edges': <Map<String, dynamic>>[
          <String, dynamic>{'from': 'a1', 'to': 'a2', 'distance_m': 15.0},
          <String, dynamic>{'from': 'b1', 'to': 'b2', 'distance_m': 30.0},
        ],
      });

      final router = CampusAStarRouter(graph: graph);
      final route = router.computeRoute(
        start: const MapGeoPoint(lat: 17.9840, lng: 79.5300),
        destination: const MapGeoPoint(lat: 17.9852, lng: 79.5322),
        destinationNodeId: 'b2',
      );

      expect(route, isNotNull);
      expect(route!.distanceMeters, greaterThan(0));
    });

    test('generates turn-by-turn maneuver steps and snap-to-route progress', () {
      final graph = CampusNavGraph.fromJson(<String, dynamic>{
        'nodes': <String, dynamic>{
          'start': <double>[17.9840, 79.5300],
          'corner': <double>[17.9850, 79.5300], // ~111m north
          'end': <double>[17.9850, 79.5310], // ~106m east (90° right turn)
        },
        'edges': <Map<String, dynamic>>[
          <String, dynamic>{'from': 'start', 'to': 'corner'},
          <String, dynamic>{'from': 'corner', 'to': 'end'},
        ],
      });

      final router = CampusAStarRouter(graph: graph);
      final route = router.computeRoute(
        start: const MapGeoPoint(lat: 17.9840, lng: 79.5300),
        destination: const MapGeoPoint(lat: 17.9850, lng: 79.5310),
        destinationNodeId: 'end',
        destinationName: 'Central Library',
      );

      expect(route, isNotNull);
      expect(route!.steps.first.maneuver, CampusManeuverType.depart);
      expect(
        route.steps.any((s) => s.maneuver == CampusManeuverType.turnRight),
        isTrue,
      );
      expect(route.steps.last.maneuver, CampusManeuverType.arrive);

      final snap = route.snapPoint(const MapGeoPoint(lat: 17.9845, lng: 79.53005));
      expect(snap, isNotNull);
      expect(snap!.distanceFromRouteMeters, lessThan(10.0));
      expect(snap.remainingDistanceMeters, greaterThan(100.0));

      final next = route.nextStepForProgress(snap.distanceAlongMeters);
      expect(next, isNotNull);
      expect(next!.step.maneuver, CampusManeuverType.turnRight);
    });
  });

  group('MapDownloadState.findMatchingVenue', () {
    const venues = <CampusVenue>[
      CampusVenue(
        venueId: 'rel_1',
        name: 'Central Library, NITW',
        category: 'academic',
        lat: 17.9844,
        lng: 79.5301,
        priority: 1,
      ),
      CampusVenue(
        venueId: 'way_2',
        name: 'ALC-Ambedkar Learning Center',
        category: 'academic',
        lat: 17.9845,
        lng: 79.5292,
        priority: 2,
      ),
      CampusVenue(
        venueId: 'way_3',
        name: 'New Academic Building (NAB)',
        category: 'academic',
        lat: 17.9844,
        lng: 79.5324,
        priority: 2,
      ),
      CampusVenue(
        venueId: 'node_4',
        name: 'Faculty Gate',
        altName: '2nd Gate',
        category: 'gate',
        lat: 17.9866,
        lng: 79.5269,
        priority: 1,
      ),
    ];

    test('matches exact id, alt_name, acronyms, and room suffixes', () {
      expect(
        MapDownloadState.findMatchingVenue(venues, 'rel_1')?.venueId,
        'rel_1',
      );
      expect(
        MapDownloadState.findMatchingVenue(venues, '2nd Gate')?.venueId,
        'node_4',
      );
      expect(
        MapDownloadState.findMatchingVenue(venues, 'ALC')?.venueId,
        'way_2',
      );
      expect(
        MapDownloadState.findMatchingVenue(venues, 'NAB 101 · Hall A')?.venueId,
        'way_3',
      );
      expect(
        MapDownloadState.findMatchingVenue(venues, 'Central Lib')?.venueId,
        'rel_1',
      );
    });
  });
}
