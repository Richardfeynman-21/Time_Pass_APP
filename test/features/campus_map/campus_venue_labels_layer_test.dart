import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:trashly/features/campus_map/data/campus_map_style_builder.dart';
import 'package:trashly/features/campus_map/domain/models/campus_map_models.dart';
import 'package:trashly/features/campus_map/presentation/widgets/campus_venue_labels_layer.dart';

CampusVenue _venue(String id, String name, {int priority = 2}) => CampusVenue(
      venueId: id,
      name: name,
      category: 'academic',
      lat: 17.984,
      lng: 79.531,
      priority: priority,
    );

void main() {
  group('layoutNonOverlappingVenueLabels', () {
    const viewport = Size(400, 800);
    Size fixedMeasure(CampusVenue _, bool _) => const Size(120, 20);

    test('prevents overlapping labels and keeps higher priority venue', () {
      final placed = layoutNonOverlappingVenueLabels(
        venues: <CampusVenue>[
          _venue('low', 'Secondary Hall', priority: 3),
          _venue('high', 'Central Library', priority: 1),
        ],
        screenPoints: const <Offset>[
          Offset(200, 300),
          Offset(205, 304),
        ],
        viewportSize: viewport,
        zoom: 16.0,
        measureSize: fixedMeasure,
      );

      expect(placed, hasLength(1));
      expect(placed.first.venue.venueId, 'high');
    });

    test('highlighted destination venue always wins collisions', () {
      final placed = layoutNonOverlappingVenueLabels(
        venues: <CampusVenue>[
          _venue('main', 'NITW Main Gate', priority: 1),
          _venue('target', 'Seminar Hall B', priority: 4),
        ],
        screenPoints: const <Offset>[
          Offset(200, 350),
          Offset(204, 352),
        ],
        viewportSize: viewport,
        zoom: 15.0,
        highlightedVenueId: 'target',
        measureSize: fixedMeasure,
      );

      expect(placed, hasLength(1));
      expect(placed.first.venue.venueId, 'target');
      expect(placed.first.isHighlighted, isTrue);
    });

    test('deduplicates identical venue names even when separated', () {
      final placed = layoutNonOverlappingVenueLabels(
        venues: <CampusVenue>[
          _venue('a', 'Auditorium', priority: 1),
          _venue('b', 'auditorium', priority: 2),
        ],
        screenPoints: const <Offset>[
          Offset(120, 250),
          Offset(280, 500),
        ],
        viewportSize: viewport,
        zoom: 17.0,
        measureSize: fixedMeasure,
      );

      expect(placed, hasLength(1));
      expect(placed.first.venue.venueId, 'a');
    });

    test('skips labels clipped under top search bar or bottom card', () {
      final placed = layoutNonOverlappingVenueLabels(
        venues: <CampusVenue>[
          _venue('top_hidden', 'Top Venue', priority: 1),
          _venue('bottom_hidden', 'Bottom Venue', priority: 1),
          _venue('visible', 'Center Venue', priority: 1),
        ],
        screenPoints: const <Offset>[
          Offset(200, 60),
          Offset(200, 760),
          Offset(200, 400),
        ],
        viewportSize: viewport,
        zoom: 16.0,
        topSafeInset: 80,
        bottomSafeInset: 100,
        measureSize: fixedMeasure,
      );

      expect(placed, hasLength(1));
      expect(placed.first.venue.venueId, 'visible');
    });

    test('gates lower-priority venues by zoom level', () {
      final venues = <CampusVenue>[
        _venue('p1', 'Main Gate', priority: 1),
        _venue('p3', 'Department Block', priority: 3),
        _venue('p6', 'Corner Shop', priority: 6),
      ];
      const points = <Offset>[
        Offset(100, 200),
        Offset(200, 400),
        Offset(300, 600),
      ];

      final zoomedOut = layoutNonOverlappingVenueLabels(
        venues: venues,
        screenPoints: points,
        viewportSize: viewport,
        zoom: 14.5,
        measureSize: fixedMeasure,
      );
      expect(zoomedOut.map((e) => e.venue.venueId), <String>['p1']);

      final zoomedIn = layoutNonOverlappingVenueLabels(
        venues: venues,
        screenPoints: points,
        viewportSize: viewport,
        zoom: 18.5,
        measureSize: fixedMeasure,
      );
      expect(
        zoomedIn.map((e) => e.venue.venueId),
        <String>['p1', 'p3', 'p6'],
      );
    });

    test('ensures no pair of placed label rects overlaps', () {
      final venues = List<CampusVenue>.generate(
        20,
        (i) => _venue('v$i', 'Venue $i', priority: (i % 4) + 1),
      );
      final points = List<Offset>.generate(
        20,
        (i) => Offset(80.0 + (i % 5) * 60.0, 180.0 + (i ~/ 5) * 28.0),
      );

      final placed = layoutNonOverlappingVenueLabels(
        venues: venues,
        screenPoints: points,
        viewportSize: viewport,
        zoom: 17.0,
        measureSize: fixedMeasure,
      );

      for (var i = 0; i < placed.length; i++) {
        for (var j = i + 1; j < placed.length; j++) {
          expect(
            placed[i].rect.overlaps(placed[j].rect),
            isFalse,
            reason:
                '${placed[i].venue.name} overlapped ${placed[j].venue.name}',
          );
        }
      }
    });
  });

  group('CampusMapStyleBuilder.styleHasNativeTextLabels', () {
    test('returns false for dot-only style.json and true for text-field symbol',
        () {
      final dotOnly = jsonEncode(<String, dynamic>{
        'version': 8,
        'layers': <Map<String, dynamic>>[
          <String, dynamic>{'id': 'label-dots', 'type': 'circle'},
        ],
      });
      expect(CampusMapStyleBuilder.styleHasNativeTextLabels(dotOnly), isFalse);

      final withText = jsonEncode(<String, dynamic>{
        'version': 8,
        'layers': <Map<String, dynamic>>[
          <String, dynamic>{
            'id': 'venue-labels',
            'type': 'symbol',
            'layout': <String, dynamic>{
              'text-field': <dynamic>['get', 'name'],
            },
          },
        ],
      });
      expect(CampusMapStyleBuilder.styleHasNativeTextLabels(withText), isTrue);
    });
  });
}
