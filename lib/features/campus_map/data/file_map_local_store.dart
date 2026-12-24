import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import '../domain/models/campus_map_models.dart';
import '../domain/services/campus_a_star_router.dart';
import '../domain/services/campus_map_services.dart';

/// Permanent on-device storage layout under `<documentsDir>/campus_map/`:
/// - `active/`    — currently live extracted map bundle + `manifest.json`
/// - `staging/`   — temporary extraction target before atomic swap
/// - `backup/`    — transient rollback copy kept only during directory swap
/// - `downloads/` — resumable `<bundleId>_v<version>.zip.part` archives
class FileMapLocalStore implements MapLocalStore {
  FileMapLocalStore({
    Future<Directory> Function()? documentsDirectoryProvider,
    this.rootFolderName = 'campus_map',
  }) : _documentsDirectoryProvider =
            documentsDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _documentsDirectoryProvider;
  final String rootFolderName;

  List<CampusVenue>? _cachedVenues;
  CampusNavGraph? _cachedGraph;

  Future<Directory> _rootDir() async {
    final docs = await _documentsDirectoryProvider();
    return Directory('${docs.path}/$rootFolderName');
  }

  Future<Directory> _activeDir() async => Directory('${(await _rootDir()).path}/active');
  Future<Directory> _stagingDir() async => Directory('${(await _rootDir()).path}/staging');
  Future<Directory> _backupDir() async => Directory('${(await _rootDir()).path}/backup');
  Future<Directory> _downloadsDir() async =>
      Directory('${(await _rootDir()).path}/downloads');

  @override
  Future<String> resolvePartFilePath(String bundleId, int version) async {
    final dir = await _downloadsDir();
    final safeId = bundleId.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    return '${dir.path}/${safeId}_v$version.zip.part';
  }

  @override
  Future<LocalMapInspection> inspectLocalState() async {
    final active = await _activeDir();
    final partialBytes = await _largestPartialFileBytes();

    if (!active.existsSync()) {
      return LocalMapInspection(
        status: LocalMapStatus.notInstalled,
        partialBytes: partialBytes,
      );
    }

    final manifest = await readInstalledManifest();
    if (manifest == null) {
      return LocalMapInspection(
        status: LocalMapStatus.corrupted,
        partialBytes: partialBytes,
        reason: 'Missing or unreadable local manifest.json.',
      );
    }

    final entryFile = File(manifest.entryFilePath);
    if (!entryFile.existsSync() || entryFile.lengthSync() == 0) {
      return LocalMapInspection(
        status: LocalMapStatus.corrupted,
        partialBytes: partialBytes,
        reason: 'Missing primary map file (${manifest.entryFileName}).',
      );
    }

    final diskUsage = await getDiskUsageBytes();
    return LocalMapInspection(
      status: LocalMapStatus.installed,
      manifest: manifest,
      diskUsageBytes: diskUsage,
      partialBytes: partialBytes,
    );
  }

  @override
  Future<LocalMapManifest?> readInstalledManifest() async {
    final active = await _activeDir();
    final manifestFile = File('${active.path}/manifest.json');
    if (!manifestFile.existsSync()) return null;

    try {
      final raw = await manifestFile.readAsString();
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final preferredFormat = MapRenderFormat.fromString(
        json['render_format']?.toString(),
      );
      final preferredEntry = json['entry_file']?.toString().trim();
      final preferredStyle = json['style_file']?.toString().trim();

      final resolvedEntry = _findEntryFileName(
        dir: active,
        format: preferredFormat,
        preferred: preferredEntry,
      );
      if (resolvedEntry == null) return null;

      final resolvedStyle = _findStyleFileName(
        dir: active,
        preferred: preferredStyle,
      );
      final hasGlyphs = Directory('${active.path}/glyphs').existsSync();

      final manifest = LocalMapManifest.fromJson(
        json,
        activeDirPath: active.path,
        resolvedEntryFile: resolvedEntry,
        resolvedStyleFile: resolvedStyle,
        hasGlyphsDir: hasGlyphs,
      );
      return manifest;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<CampusVenue>> readVenues() async {
    if (_cachedVenues != null) return _cachedVenues!;
    final active = await _activeDir();
    final venuesFile = File('${active.path}/venues.json');
    if (!venuesFile.existsSync()) return const <CampusVenue>[];

    final path = venuesFile.path;
    try {
      final venues = await Isolate.run<List<CampusVenue>>(() {
        final raw = File(path).readAsStringSync();
        final decoded = jsonDecode(raw);
        if (decoded is! List<dynamic>) return const <CampusVenue>[];
        return decoded
            .whereType<Map<String, dynamic>>()
            .map(CampusVenue.fromJson)
            .where((v) => v.name.isNotEmpty)
            .toList(growable: false);
      });
      _cachedVenues = venues;
      return venues;
    } catch (_) {
      return const <CampusVenue>[];
    }
  }

  @override
  Future<CampusNavGraph?> readGraph() async {
    if (_cachedGraph != null) return _cachedGraph;
    final active = await _activeDir();
    final graphFile = File('${active.path}/graph.json');
    if (!graphFile.existsSync()) return null;

    final path = graphFile.path;
    try {
      final graph = await Isolate.run<CampusNavGraph?>(() {
        final raw = File(path).readAsStringSync();
        final decoded = jsonDecode(raw);
        if (decoded is! Map<String, dynamic>) return null;
        return CampusNavGraph.fromJson(decoded);
      });
      _cachedGraph = graph;
      return graph;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> verifyChecksum({
    required String filePath,
    required String expectedSha256,
  }) async {
    final normalizedExpected = expectedSha256.trim().toLowerCase();
    if (normalizedExpected.isEmpty) return;

    final file = File(filePath);
    if (!file.existsSync()) {
      throw const MapBundleCorruptedException(
        'Downloaded archive file was not found on disk.',
      );
    }

    final actual = await Isolate.run<String>(() async {
      final digest = await sha256.bind(File(filePath).openRead()).first;
      return digest.toString().toLowerCase();
    });

    if (actual != normalizedExpected) {
      if (file.existsSync()) {
        await file.delete();
      }
      throw MapChecksumMismatchException(
        expected: normalizedExpected,
        actual: actual,
      );
    }
  }

  @override
  Future<LocalMapManifest> extractAndSwapAtomically({
    required String zipPath,
    required RemoteMapManifest manifest,
  }) async {
    final active = await _activeDir();
    final staging = await _stagingDir();
    final backup = await _backupDir();

    final stagingPath = staging.path;
    final expectedFileChecksums = manifest.fileChecksums;
    final preferredEntry = manifest.entryFile;
    final preferredStyle = manifest.styleFile;
    final renderFormatWire = manifest.renderFormat.wireValue;

    final extractionResult = await Isolate.run<_ExtractionOutcome>(() async {
      final zipFile = File(zipPath);
      if (!zipFile.existsSync() || zipFile.lengthSync() == 0) {
        throw const MapBundleCorruptedException('Downloaded zip archive is empty.');
      }

      final stagingDir = Directory(stagingPath);
      if (stagingDir.existsSync()) {
        stagingDir.deleteSync(recursive: true);
      }
      stagingDir.createSync(recursive: true);

      final bytes = zipFile.readAsBytesSync();
      final archive = ZipDecoder().decodeBytes(bytes);

      var extractedCount = 0;
      for (final entry in archive) {
        if (!entry.isFile) continue;
        final normalized = _sanitizeArchiveEntryPath(entry.name);
        if (normalized == null) continue;

        final outFile = File('${stagingDir.path}/$normalized');
        outFile.parent.createSync(recursive: true);
        final content = entry.content as List<int>;
        outFile.writeAsBytesSync(content, flush: true);
        extractedCount++;
      }

      if (extractedCount == 0) {
        throw const MapBundleCorruptedException(
          'Downloaded zip archive contained no files.',
        );
      }

      // Verify optional per-file checksums when declared in the manifest.
      for (final check in expectedFileChecksums.entries) {
        final safeRel = _sanitizeArchiveEntryPath(check.key);
        if (safeRel == null) continue;
        final f = File('${stagingDir.path}/$safeRel');
        if (!f.existsSync()) {
          throw MapBundleCorruptedException(
            'Missing expected file "$safeRel" in map bundle.',
          );
        }
        final digest = await sha256.bind(f.openRead()).first;
        if (digest.toString().toLowerCase() != check.value.toLowerCase()) {
          throw MapChecksumMismatchException(
            expected: check.value.toLowerCase(),
            actual: digest.toString().toLowerCase(),
          );
        }
      }

      final apiFormat = MapRenderFormat.fromString(renderFormatWire);
      var resolvedFormat = apiFormat;
      var resolvedPreferredStyle = preferredStyle;
      var entryFile = _findEntryFileName(
        dir: stagingDir,
        format: apiFormat,
        preferred: preferredEntry,
      );

      // If the API manifest's render_format/entry_file doesn't match what is
      // actually inside the zip (e.g. API says "pmtiles" while zip contains
      // GeoJSON), fall back to the zip's own manifest.json, then auto-detect.
      if (entryFile == null) {
        final bundledManifestFile = File('${stagingDir.path}/manifest.json');
        if (bundledManifestFile.existsSync()) {
          try {
            final bundledJson = jsonDecode(
              bundledManifestFile.readAsStringSync(),
            );
            if (bundledJson is Map<String, dynamic>) {
              final bundledFormat = MapRenderFormat.fromString(
                bundledJson['render_format']?.toString(),
              );
              final bundledEntry = bundledJson['entry_file']?.toString().trim();
              final candidate = _findEntryFileName(
                dir: stagingDir,
                format: bundledFormat,
                preferred: bundledEntry,
              );
              if (candidate != null) {
                resolvedFormat = bundledFormat;
                entryFile = candidate;
                resolvedPreferredStyle ??=
                    bundledJson['style_file']?.toString().trim();
              }
            }
          } catch (_) {
            // Ignore malformed bundled manifest and try extension auto-detect.
          }
        }
      }

      if (entryFile == null) {
        for (final fallbackFormat in MapRenderFormat.values) {
          if (fallbackFormat == apiFormat) continue;
          final candidate = _findEntryFileName(
            dir: stagingDir,
            format: fallbackFormat,
          );
          if (candidate != null) {
            resolvedFormat = fallbackFormat;
            entryFile = candidate;
            break;
          }
        }
      }

      if (entryFile == null) {
        throw const MapBundleCorruptedException(
          'No valid map file (.pmtiles, .mbtiles, or .geojson) found in map bundle.',
        );
      }

      final styleFile = _findStyleFileName(
        dir: stagingDir,
        preferred: resolvedPreferredStyle,
      );
      final hasGlyphs = Directory('${stagingDir.path}/glyphs').existsSync();

      return _ExtractionOutcome(
        renderFormat: resolvedFormat,
        entryFileName: entryFile,
        styleFileName: styleFile,
        hasGlyphsDir: hasGlyphs,
      );
    });

    // Write authoritative local manifest into staging before swapping using
    // the actual format detected inside the extracted bundle.
    final localManifestForStaging = LocalMapManifest(
      bundleId: manifest.bundleId,
      version: manifest.version,
      campusName: manifest.campusName,
      renderFormat: extractionResult.renderFormat,
      bounds: manifest.bounds,
      center: manifest.center,
      installedAtIso: DateTime.now().toUtc().toIso8601String(),
      activeDirPath: active.path,
      entryFileName: extractionResult.entryFileName,
      styleFileName: extractionResult.styleFileName,
      hasGlyphsDir: extractionResult.hasGlyphsDir,
      remoteUpdatedAt: manifest.updatedAt,
      zipSha256: manifest.sha256,
      fileChecksums: manifest.fileChecksums,
    );
    final manifestFile = File('${staging.path}/manifest.json');
    await manifestFile.writeAsString(
      const JsonEncoder.withIndent('  ').convert(localManifestForStaging.toJson()),
      flush: true,
    );

    // Atomic directory swap with rollback if renaming staging -> active fails.
    if (backup.existsSync()) {
      await backup.delete(recursive: true);
    }
    final hadActive = active.existsSync();
    if (hadActive) {
      await active.rename(backup.path);
    }

    try {
      await staging.rename(active.path);
    } catch (error) {
      if (hadActive && backup.existsSync()) {
        await backup.rename(active.path);
      }
      rethrow;
    }

    if (backup.existsSync()) {
      await backup.delete(recursive: true);
    }

    // Remove the temporary downloaded archive once installed.
    final zipFile = File(zipPath);
    if (zipFile.existsSync()) {
      await zipFile.delete();
    }

    _cachedVenues = null;
    _cachedGraph = null;
    return localManifestForStaging;
  }

  @override
  Future<int> getDiskUsageBytes() async {
    final active = await _activeDir();
    if (!active.existsSync()) return 0;
    var total = 0;
    await for (final entity in active.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }

  @override
  Future<void> deletePartialFile(String bundleId, int version) async {
    final path = await resolvePartFilePath(bundleId, version);
    final file = File(path);
    if (file.existsSync()) {
      await file.delete();
    }
  }

  @override
  Future<void> deleteLocalMap() async {
    _cachedVenues = null;
    _cachedGraph = null;
    final root = await _rootDir();
    if (root.existsSync()) {
      await root.delete(recursive: true);
    }
  }

  Future<int> _largestPartialFileBytes() async {
    final downloads = await _downloadsDir();
    if (!downloads.existsSync()) return 0;
    var maxBytes = 0;
    await for (final entity in downloads.list(followLinks: false)) {
      if (entity is File && entity.path.endsWith('.part')) {
        final len = await entity.length();
        if (len > maxBytes) maxBytes = len;
      }
    }
    return maxBytes;
  }
}

class _ExtractionOutcome {
  const _ExtractionOutcome({
    required this.renderFormat,
    required this.entryFileName,
    required this.styleFileName,
    required this.hasGlyphsDir,
  });

  final MapRenderFormat renderFormat;
  final String entryFileName;
  final String? styleFileName;
  final bool hasGlyphsDir;
}

/// Prevents zip-slip traversal (`../`, absolute paths, Windows separators).
String? _sanitizeArchiveEntryPath(String rawName) {
  var cleaned = rawName.replaceAll('\\', '/').trim();
  while (cleaned.startsWith('./')) {
    cleaned = cleaned.substring(2);
  }
  if (cleaned.isEmpty ||
      cleaned.startsWith('/') ||
      cleaned.contains('..') ||
      cleaned.contains('\x00') ||
      cleaned.startsWith('__MACOSX/')) {
    return null;
  }
  return cleaned;
}

String? _findEntryFileName({
  required Directory dir,
  required MapRenderFormat format,
  String? preferred,
}) {
  if (preferred != null && preferred.trim().isNotEmpty) {
    final candidate = _sanitizeArchiveEntryPath(preferred);
    if (candidate != null) {
      final f = File('${dir.path}/$candidate');
      if (f.existsSync() && f.lengthSync() > 0) return candidate;
    }
  }

  final fallbackNames = switch (format) {
    MapRenderFormat.pmtiles => const <String>[
        'campus.pmtiles',
        'tiles.pmtiles',
        'map.pmtiles',
      ],
    MapRenderFormat.mbtiles => const <String>[
        'campus.mbtiles',
        'tiles.mbtiles',
        'map.mbtiles',
      ],
    MapRenderFormat.geojson => const <String>[
        'campus_layers.geojson',
        'campus.geojson',
        'map.geojson',
      ],
  };

  for (final name in fallbackNames) {
    final f = File('${dir.path}/$name');
    if (f.existsSync() && f.lengthSync() > 0) return name;
  }

  final expectedExt = '.${format.wireValue}';
  for (final entity in dir.listSync(recursive: true, followLinks: false)) {
    if (entity is File &&
        entity.path.toLowerCase().endsWith(expectedExt) &&
        entity.lengthSync() > 0) {
      return entity.path
          .substring(dir.path.length + 1)
          .replaceAll('\\', '/');
    }
  }
  return null;
}

String? _findStyleFileName({
  required Directory dir,
  String? preferred,
}) {
  if (preferred != null && preferred.trim().isNotEmpty) {
    final candidate = _sanitizeArchiveEntryPath(preferred);
    if (candidate != null) {
      final f = File('${dir.path}/$candidate');
      if (f.existsSync() && f.lengthSync() > 0) return candidate;
    }
  }
  final defaultStyle = File('${dir.path}/style.json');
  if (defaultStyle.existsSync() && defaultStyle.lengthSync() > 0) {
    return 'style.json';
  }
  return null;
}
