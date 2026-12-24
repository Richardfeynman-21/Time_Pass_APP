import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/campus_map/data/campus_map_style_builder.dart';
import 'package:trashly/features/campus_map/data/file_map_local_store.dart';
import 'package:trashly/features/campus_map/domain/models/campus_map_models.dart';

void main() {
  test('falls back to bundled GeoJSON manifest when API claims pmtiles',
      () async {
    final tempDir = await Directory.systemTemp.createTemp('campus_map_test_');
    addTearDown(() async {
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    final archive = Archive();
    void addText(String name, String text) {
      final bytes = utf8.encode(text);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    addText(
      'campus_layers.geojson',
      jsonEncode(<String, dynamic>{
        'type': 'FeatureCollection',
        'features': <dynamic>[],
      }),
    );
    addText(
      'style.json',
      jsonEncode(<String, dynamic>{
        'version': 8,
        'sources': <String, dynamic>{
          'campus': <String, dynamic>{
            'type': 'geojson',
            'data': './campus_layers.geojson',
          },
        },
        'layers': <dynamic>[],
      }),
    );
    addText(
      'venues.json',
      jsonEncode(<Map<String, dynamic>>[
        <String, dynamic>{
          'venue_id': 'rel_1',
          'name': 'Central Library, NITW',
          'category': 'academic',
          'lat': 17.984413,
          'lng': 79.530184,
          'priority': 1,
          'node_id': 'n1',
        },
      ]),
    );
    addText(
      'manifest.json',
      jsonEncode(<String, dynamic>{
        'bundle_id': 'nitw_campus_map',
        'version': 1,
        'campus_name': 'NIT Warangal',
        'render_format': 'geojson',
        'entry_file': 'campus_layers.geojson',
        'style_file': 'style.json',
      }),
    );

    final zipFile = File('${tempDir.path}/bundle.zip');
    await zipFile.writeAsBytes(ZipEncoder().encode(archive));

    final store = FileMapLocalStore(
      documentsDirectoryProvider: () async => tempDir,
    );

    const mismatchedRemote = RemoteMapManifest(
      bundleId: 'nitw_campus_map',
      version: 1,
      campusName: 'NIT Warangal',
      renderFormat: MapRenderFormat.pmtiles,
      downloadUrl: '/campus/map/bundle?version=1',
      sizeBytes: 100,
      sha256: '',
      bounds: MapBundleBounds(
        north: 18.016661,
        south: 17.960446,
        east: 79.559875,
        west: 79.515247,
      ),
      center: MapGeoPoint(lat: 17.988554, lng: 79.537561),
      updatedAt: '2026-12-24T14:47:33Z',
      entryFile: 'campus.pmtiles',
    );

    final installed = await store.extractAndSwapAtomically(
      zipPath: zipFile.path,
      manifest: mismatchedRemote,
    );

    expect(installed.renderFormat, MapRenderFormat.geojson);
    expect(installed.entryFileName, 'campus_layers.geojson');
    expect(installed.styleFileName, 'style.json');

    final inspection = await store.inspectLocalState();
    expect(inspection.status, LocalMapStatus.installed);
    expect(inspection.manifest?.renderFormat, MapRenderFormat.geojson);

    final venues = await store.readVenues();
    expect(venues, hasLength(1));
    expect(venues.first.name, 'Central Library, NITW');

    final styleJson = await CampusMapStyleBuilder.buildStyleJson(
      manifest: installed,
      isDark: false,
    );
    final decodedStyle = jsonDecode(styleJson) as Map<String, dynamic>;
    final sources = decodedStyle['sources'] as Map<String, dynamic>;
    final campus = sources['campus'] as Map<String, dynamic>;
    expect(
      campus['data'],
      'file://${installed.entryFilePath}',
    );
  });
}
