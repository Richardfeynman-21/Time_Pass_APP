import 'dart:convert';
import 'dart:io';

import '../domain/models/campus_map_models.dart';

/// Builds a 100% offline MapLibre Style Spec v8 JSON document pointing strictly
/// at files inside [LocalMapManifest.activeDirPath].
///
/// - If the bundle includes its own `style.json`, relative `./` URLs are
///   rewritten to local `file://` / `pmtiles://` / `mbtiles://` URIs.
/// - Otherwise generates a calm Uber-inspired dark/light style with real GPU
///   3D `fill-extrusion` buildings, parks, water, roads, and footpaths.
abstract final class CampusMapStyleBuilder {
  static Future<String> buildStyleJson({
    required LocalMapManifest manifest,
    required bool isDark,
    CampusVenue? highlightedVenue,
  }) async {
    final bundledStylePath = manifest.styleFilePath;
    if (bundledStylePath != null) {
      final styleFile = File(bundledStylePath);
      if (styleFile.existsSync()) {
        try {
          final raw = await styleFile.readAsString();
          return _rewriteLocalUrls(raw, manifest);
        } catch (_) {
          // Fall through to generated style if bundled style.json is malformed.
        }
      }
    }

    final style = switch (manifest.renderFormat) {
      MapRenderFormat.pmtiles => _buildVectorTileStyle(
          sourceUrl: 'pmtiles://${manifest.entryFilePath}',
          manifest: manifest,
          isDark: isDark,
          highlightedVenue: highlightedVenue,
        ),
      MapRenderFormat.mbtiles => _buildVectorTileStyle(
          sourceUrl: 'mbtiles://${manifest.entryFilePath}',
          manifest: manifest,
          isDark: isDark,
          highlightedVenue: highlightedVenue,
        ),
      MapRenderFormat.geojson => _buildGeoJsonStyle(
          manifest: manifest,
          isDark: isDark,
          highlightedVenue: highlightedVenue,
        ),
    };

    return jsonEncode(style);
  }

  /// Returns `true` when the style JSON already contains a `symbol` layer with
  /// a `text-field` (meaning native MapLibre text labels are active).
  static bool styleHasNativeTextLabels(String styleJson) {
    try {
      final decoded = jsonDecode(styleJson);
      if (decoded is! Map<String, dynamic>) return false;
      final layers = decoded['layers'];
      if (layers is! List<dynamic>) return false;
      for (final layer in layers) {
        if (layer is! Map<String, dynamic>) continue;
        if (layer['type'] != 'symbol') continue;
        final layout = layer['layout'];
        if (layout is Map<String, dynamic> &&
            layout.containsKey('text-field')) {
          return true;
        }
      }
    } catch (_) {
      return false;
    }
    return false;
  }

  static String _rewriteLocalUrls(String rawJson, LocalMapManifest manifest) {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) return rawJson;

    final dir = manifest.activeDirPath;
    final glyphs = decoded['glyphs'];
    if (glyphs is String && glyphs.startsWith('./')) {
      decoded['glyphs'] = 'file://$dir/${glyphs.substring(2)}';
    }
    final sprite = decoded['sprite'];
    if (sprite is String && sprite.startsWith('./')) {
      decoded['sprite'] = 'file://$dir/${sprite.substring(2)}';
    }

    final sources = decoded['sources'];
    if (sources is Map<String, dynamic>) {
      for (final value in sources.values) {
        if (value is! Map<String, dynamic>) continue;
        final url = value['url'];
        if (url is String && url.startsWith('./')) {
          final rel = url.substring(2);
          final absPath = '$dir/$rel';
          if (rel.endsWith('.pmtiles')) {
            value['url'] = 'pmtiles://$absPath';
          } else if (rel.endsWith('.mbtiles')) {
            value['url'] = 'mbtiles://$absPath';
          } else {
            value['url'] = 'file://$absPath';
          }
        }
        final data = value['data'];
        if (data is String && data.startsWith('./')) {
          value['data'] = 'file://$dir/${data.substring(2)}';
        }
      }
    }

    // Hide orphan unlabeled `label-dots` circles so only collision-checked
    // Flutter labels render their matching anchor dot (zero stray dots).
    final layers = decoded['layers'];
    if (layers is List<dynamic>) {
      final hasNativeText = styleHasNativeTextLabels(jsonEncode(decoded));
      if (!hasNativeText) {
        decoded['layers'] = layers.where((layer) {
          if (layer is! Map<String, dynamic>) return true;
          final id = layer['id']?.toString().toLowerCase() ?? '';
          return !(layer['type'] == 'circle' && id.contains('label'));
        }).toList(growable: false);
      }
    }

    return jsonEncode(decoded);
  }

  static Map<String, dynamic> _buildGeoJsonStyle({
    required LocalMapManifest manifest,
    required bool isDark,
    CampusVenue? highlightedVenue,
  }) {
    final palette = _MapPalette.forTheme(isDark);
    final layers = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'background',
        'type': 'background',
        'paint': <String, dynamic>{'background-color': palette.background},
      },
      <String, dynamic>{
        'id': 'parks-fill',
        'type': 'fill',
        'source': 'campus',
        'filter': <dynamic>[
          'in',
          <dynamic>['get', 'layer'],
          <dynamic>['literal', <String>['park', 'parks', 'pitch', 'green']],
        ],
        'paint': <String, dynamic>{
          'fill-color': palette.park,
          'fill-opacity': 1.0,
        },
      },
      <String, dynamic>{
        'id': 'water-fill',
        'type': 'fill',
        'source': 'campus',
        'filter': <dynamic>[
          '==',
          <dynamic>['get', 'layer'],
          'water',
        ],
        'paint': <String, dynamic>{
          'fill-color': palette.water,
          'fill-opacity': 1.0,
        },
      },
      <String, dynamic>{
        'id': 'footpaths',
        'type': 'line',
        'source': 'campus',
        'minzoom': 15.2,
        'filter': <dynamic>[
          'in',
          <dynamic>['get', 'layer'],
          <dynamic>['literal', <String>['footpath', 'footpaths', 'path']],
        ],
        'layout': const <String, dynamic>{
          'line-cap': 'round',
          'line-join': 'round',
        },
        'paint': <String, dynamic>{
          'line-color': palette.footpath,
          'line-width': <dynamic>[
            'interpolate',
            <dynamic>['linear'],
            <dynamic>['zoom'],
            15.2,
            0.8,
            18,
            2.2,
          ],
        },
      },
      <String, dynamic>{
        'id': 'roads-casing',
        'type': 'line',
        'source': 'campus',
        'filter': <dynamic>[
          'in',
          <dynamic>['get', 'layer'],
          <dynamic>['literal', <String>['road', 'roads']],
        ],
        'layout': const <String, dynamic>{
          'line-cap': 'round',
          'line-join': 'round',
        },
        'paint': <String, dynamic>{
          'line-color': palette.roadCasing,
          'line-width': <dynamic>[
            'interpolate',
            <dynamic>['linear'],
            <dynamic>['zoom'],
            14,
            3.5,
            16,
            7.0,
            18,
            12.0,
          ],
        },
      },
      <String, dynamic>{
        'id': 'roads',
        'type': 'line',
        'source': 'campus',
        'filter': <dynamic>[
          'in',
          <dynamic>['get', 'layer'],
          <dynamic>['literal', <String>['road', 'roads']],
        ],
        'layout': const <String, dynamic>{
          'line-cap': 'round',
          'line-join': 'round',
        },
        'paint': <String, dynamic>{
          'line-color': palette.road,
          'line-width': <dynamic>[
            'interpolate',
            <dynamic>['linear'],
            <dynamic>['zoom'],
            14,
            2.0,
            16,
            5.0,
            18,
            9.5,
          ],
        },
      },
      <String, dynamic>{
        'id': 'buildings-3d',
        'type': 'fill-extrusion',
        'source': 'campus',
        'filter': <dynamic>[
          'in',
          <dynamic>['get', 'layer'],
          <dynamic>['literal', <String>['building', 'buildings']],
        ],
        'paint': <String, dynamic>{
          'fill-extrusion-color': palette.building,
          'fill-extrusion-height': <dynamic>[
            'coalesce',
            <dynamic>['get', 'height'],
            10,
          ],
          'fill-extrusion-base': <dynamic>[
            'coalesce',
            <dynamic>['get', 'min_height'],
            0,
          ],
          'fill-extrusion-opacity': 0.92,
        },
      },
      if (manifest.hasGlyphsDir)
        <String, dynamic>{
          'id': 'venue-labels',
          'type': 'symbol',
          'source': 'campus',
          'minzoom': 15.5,
          'filter': <dynamic>[
            'in',
            <dynamic>['get', 'layer'],
            <dynamic>['literal', <String>['label', 'labels', 'venue']],
          ],
          'layout': const <String, dynamic>{
            'text-field': <dynamic>['get', 'name'],
            'text-size': 11.5,
            'text-max-width': 8,
            'text-anchor': 'center',
          },
          'paint': <String, dynamic>{
            'text-color': palette.labelInk,
            'text-halo-color': palette.labelHalo,
            'text-halo-width': 1.4,
          },
        },
    ];

    final sources = <String, dynamic>{
      'campus': <String, dynamic>{
        'type': 'geojson',
        'data': 'file://${manifest.entryFilePath}',
      },
    };

    if (highlightedVenue != null) {
      sources['highlighted-venue'] = <String, dynamic>{
        'type': 'geojson',
        'data': <String, dynamic>{
          'type': 'FeatureCollection',
          'features': <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'Feature',
              'geometry': <String, dynamic>{
                'type': 'Point',
                'coordinates': <double>[
                  highlightedVenue.lng,
                  highlightedVenue.lat,
                ],
              },
              'properties': <String, dynamic>{
                'name': highlightedVenue.name,
              },
            },
          ],
        },
      };
      layers.addAll(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'destination-halo',
          'type': 'circle',
          'source': 'highlighted-venue',
          'paint': <String, dynamic>{
            'circle-radius': 15,
            'circle-color': '#E5232F',
            'circle-opacity': 0.22,
          },
        },
        <String, dynamic>{
          'id': 'destination-pin',
          'type': 'circle',
          'source': 'highlighted-venue',
          'paint': <String, dynamic>{
            'circle-radius': 7,
            'circle-color': '#E5232F',
            'circle-stroke-width': 2.5,
            'circle-stroke-color': '#FFFFFF',
          },
        },
      ]);
    }

    return <String, dynamic>{
      'version': 8,
      'name': '${manifest.campusName} Offline',
      if (manifest.hasGlyphsDir)
        'glyphs': 'file://${manifest.glyphsDirPath}/{fontstack}/{range}.pbf',
      'sources': sources,
      'layers': layers,
    };
  }

  static Map<String, dynamic> _buildVectorTileStyle({
    required String sourceUrl,
    required LocalMapManifest manifest,
    required bool isDark,
    CampusVenue? highlightedVenue,
  }) {
    final palette = _MapPalette.forTheme(isDark);
    final layers = <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'background',
        'type': 'background',
        'paint': <String, dynamic>{'background-color': palette.background},
      },
      <String, dynamic>{
        'id': 'parks',
        'type': 'fill',
        'source': 'campus_tiles',
        'source-layer': 'parks',
        'paint': <String, dynamic>{'fill-color': palette.park},
      },
      <String, dynamic>{
        'id': 'water',
        'type': 'fill',
        'source': 'campus_tiles',
        'source-layer': 'water',
        'paint': <String, dynamic>{'fill-color': palette.water},
      },
      <String, dynamic>{
        'id': 'footpaths',
        'type': 'line',
        'source': 'campus_tiles',
        'source-layer': 'footpaths',
        'minzoom': 15.2,
        'paint': <String, dynamic>{
          'line-color': palette.footpath,
          'line-width': 1.4,
        },
      },
      <String, dynamic>{
        'id': 'roads-casing',
        'type': 'line',
        'source': 'campus_tiles',
        'source-layer': 'roads',
        'paint': <String, dynamic>{
          'line-color': palette.roadCasing,
          'line-width': 7.5,
        },
      },
      <String, dynamic>{
        'id': 'roads',
        'type': 'line',
        'source': 'campus_tiles',
        'source-layer': 'roads',
        'paint': <String, dynamic>{
          'line-color': palette.road,
          'line-width': 5.0,
        },
      },
      <String, dynamic>{
        'id': 'buildings-3d',
        'type': 'fill-extrusion',
        'source': 'campus_tiles',
        'source-layer': 'buildings',
        'paint': <String, dynamic>{
          'fill-extrusion-color': palette.building,
          'fill-extrusion-height': <dynamic>[
            'coalesce',
            <dynamic>['get', 'height'],
            10,
          ],
          'fill-extrusion-opacity': 0.92,
        },
      },
      if (manifest.hasGlyphsDir)
        <String, dynamic>{
          'id': 'labels',
          'type': 'symbol',
          'source': 'campus_tiles',
          'source-layer': 'labels',
          'minzoom': 15.5,
          'layout': const <String, dynamic>{
            'text-field': <dynamic>['get', 'name'],
            'text-size': 11.5,
          },
          'paint': <String, dynamic>{
            'text-color': palette.labelInk,
            'text-halo-color': palette.labelHalo,
            'text-halo-width': 1.4,
          },
        },
    ];

    final sources = <String, dynamic>{
      'campus_tiles': <String, dynamic>{
        'type': 'vector',
        'url': sourceUrl,
      },
    };

    if (highlightedVenue != null) {
      sources['highlighted-venue'] = <String, dynamic>{
        'type': 'geojson',
        'data': <String, dynamic>{
          'type': 'FeatureCollection',
          'features': <Map<String, dynamic>>[
            <String, dynamic>{
              'type': 'Feature',
              'geometry': <String, dynamic>{
                'type': 'Point',
                'coordinates': <double>[
                  highlightedVenue.lng,
                  highlightedVenue.lat,
                ],
              },
              'properties': <String, dynamic>{'name': highlightedVenue.name},
            },
          ],
        },
      };
      layers.addAll(<Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'destination-halo',
          'type': 'circle',
          'source': 'highlighted-venue',
          'paint': <String, dynamic>{
            'circle-radius': 15,
            'circle-color': '#E5232F',
            'circle-opacity': 0.22,
          },
        },
        <String, dynamic>{
          'id': 'destination-pin',
          'type': 'circle',
          'source': 'highlighted-venue',
          'paint': <String, dynamic>{
            'circle-radius': 7,
            'circle-color': '#E5232F',
            'circle-stroke-width': 2.5,
            'circle-stroke-color': '#FFFFFF',
          },
        },
      ]);
    }

    return <String, dynamic>{
      'version': 8,
      'name': '${manifest.campusName} Offline',
      if (manifest.hasGlyphsDir)
        'glyphs': 'file://${manifest.glyphsDirPath}/{fontstack}/{range}.pbf',
      'sources': sources,
      'layers': layers,
    };
  }
}

class _MapPalette {
  const _MapPalette({
    required this.background,
    required this.park,
    required this.water,
    required this.road,
    required this.roadCasing,
    required this.footpath,
    required this.building,
    required this.labelInk,
    required this.labelHalo,
  });

  final String background;
  final String park;
  final String water;
  final String road;
  final String roadCasing;
  final String footpath;
  final String building;
  final String labelInk;
  final String labelHalo;

  static _MapPalette forTheme(bool isDark) {
    if (isDark) {
      return const _MapPalette(
        background: '#0B0E14',
        park: '#10211B',
        water: '#102233',
        road: '#202633',
        roadCasing: '#11151E',
        footpath: '#1B202C',
        building: '#2A3142',
        labelInk: '#F1F5F9',
        labelHalo: '#0B0E14',
      );
    }
    return const _MapPalette(
      background: '#F0F2F5',
      park: '#DCEEE2',
      water: '#CFE4F8',
      road: '#FFFFFF',
      roadCasing: '#DFE3EC',
      footpath: '#E5E8EF',
      building: '#D7DCE6',
      labelInk: '#0F172A',
      labelHalo: '#FFFFFF',
    );
  }
}
