import 'package:flutter/foundation.dart' show immutable;

import '../services/campus_a_star_router.dart';

/// Rendering source format shipped inside the offline campus map bundle.
enum MapRenderFormat {
  geojson,
  pmtiles,
  mbtiles;

  static MapRenderFormat fromString(String? raw) {
    return switch (raw?.trim().toLowerCase()) {
      'pmtiles' => MapRenderFormat.pmtiles,
      'mbtiles' => MapRenderFormat.mbtiles,
      _ => MapRenderFormat.geojson,
    };
  }

  String get wireValue => name;

  String get displayLabel => switch (this) {
        MapRenderFormat.geojson => 'GeoJSON',
        MapRenderFormat.pmtiles => 'PMTiles',
        MapRenderFormat.mbtiles => 'MBTiles',
      };
}

/// Geographic bounding box of the campus map bundle (WGS84 degrees).
@immutable
class MapBundleBounds {
  const MapBundleBounds({
    required this.north,
    required this.south,
    required this.east,
    required this.west,
  });

  final double north;
  final double south;
  final double east;
  final double west;

  double get centerLat => (north + south) * 0.5;
  double get centerLng => (east + west) * 0.5;

  factory MapBundleBounds.fromJson(Map<String, dynamic> json) {
    return MapBundleBounds(
      north: (json['north'] as num).toDouble(),
      south: (json['south'] as num).toDouble(),
      east: (json['east'] as num).toDouble(),
      west: (json['west'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'north': north,
        'south': south,
        'east': east,
        'west': west,
      };
}

/// Geographic center coordinate (WGS84 degrees).
@immutable
class MapGeoPoint {
  const MapGeoPoint({required this.lat, required this.lng});

  final double lat;
  final double lng;

  factory MapGeoPoint.fromJson(Map<String, dynamic> json) {
    return MapGeoPoint(
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'lat': lat,
        'lng': lng,
      };
}

/// Metadata returned by `GET /campus/map/manifest` on the backend API.
@immutable
class RemoteMapManifest {
  const RemoteMapManifest({
    required this.bundleId,
    required this.version,
    required this.campusName,
    required this.renderFormat,
    required this.downloadUrl,
    required this.sizeBytes,
    required this.sha256,
    required this.bounds,
    required this.center,
    required this.updatedAt,
    this.requiresAuth = false,
    this.minAppVersion,
    this.entryFile,
    this.styleFile,
    this.fileChecksums = const <String, String>{},
  });

  final String bundleId;
  final int version;
  final String campusName;
  final MapRenderFormat renderFormat;

  /// Absolute URL (e.g. pre-signed R2/S3) or backend-relative path
  /// (e.g. `/campus/map/bundle?version=3`).
  final String downloadUrl;

  /// Compressed `.zip` bundle size in bytes.
  final int sizeBytes;

  /// Expected lowercase hex SHA-256 checksum of the downloaded `.zip`.
  final String sha256;

  final MapBundleBounds bounds;
  final MapGeoPoint center;
  final String updatedAt;

  /// Whether `downloadUrl` should receive the backend JWT when same-origin.
  final bool requiresAuth;

  /// Optional minimum client version required for this bundle schema.
  final String? minAppVersion;

  /// Primary render file inside the bundle (e.g. `campus_layers.geojson`,
  /// `campus.pmtiles`, or `campus.mbtiles`).
  final String? entryFile;

  /// Optional MapLibre Style Spec v8 JSON file inside the bundle.
  final String? styleFile;

  /// Optional map of relative file path -> expected hex SHA-256 checksum.
  final Map<String, String> fileChecksums;

  factory RemoteMapManifest.fromJson(Map<String, dynamic> json) {
    final rawChecksums = json['file_checksums'] ?? json['files'];
    final checksums = <String, String>{};
    if (rawChecksums is Map<String, dynamic>) {
      for (final entry in rawChecksums.entries) {
        final value = entry.value;
        if (value is String && value.trim().isNotEmpty) {
          checksums[entry.key] = value.trim().toLowerCase();
        } else if (value is Map<String, dynamic> && value['sha256'] != null) {
          checksums[entry.key] = value['sha256'].toString().trim().toLowerCase();
        }
      }
    }

    final boundsJson = json['bounds'] as Map<String, dynamic>?;
    final bounds = boundsJson != null
        ? MapBundleBounds.fromJson(boundsJson)
        : const MapBundleBounds(
            north: 17.98894,
            south: 17.97794,
            east: 79.53745,
            west: 79.52632,
          );

    final centerJson = json['center'] as Map<String, dynamic>?;
    final center = centerJson != null
        ? MapGeoPoint.fromJson(centerJson)
        : MapGeoPoint(lat: bounds.centerLat, lng: bounds.centerLng);

    final format = MapRenderFormat.fromString(
      json['render_format']?.toString(),
    );

    return RemoteMapManifest(
      bundleId: json['bundle_id']?.toString().trim().isNotEmpty == true
          ? json['bundle_id'].toString().trim()
          : 'campus_map',
      version: (json['version'] as num?)?.toInt() ?? 1,
      campusName: json['campus_name']?.toString().trim().isNotEmpty == true
          ? json['campus_name'].toString().trim()
          : 'Campus',
      renderFormat: format,
      downloadUrl: json['download_url']?.toString().trim() ?? '',
      sizeBytes: (json['size_bytes'] as num?)?.toInt() ?? 0,
      sha256: (json['sha256']?.toString().trim() ?? '').toLowerCase(),
      bounds: bounds,
      center: center,
      updatedAt: json['updated_at']?.toString() ??
          json['built_at']?.toString() ??
          '',
      requiresAuth: json['requires_auth'] == true,
      minAppVersion: json['min_app_version']?.toString(),
      entryFile: json['entry_file']?.toString().trim(),
      styleFile: json['style_file']?.toString().trim(),
      fileChecksums: checksums,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bundle_id': bundleId,
        'version': version,
        'campus_name': campusName,
        'render_format': renderFormat.wireValue,
        'download_url': downloadUrl,
        'size_bytes': sizeBytes,
        'sha256': sha256,
        'bounds': bounds.toJson(),
        'center': center.toJson(),
        'updated_at': updatedAt,
        'requires_auth': requiresAuth,
        if (minAppVersion != null) 'min_app_version': minAppVersion,
        if (entryFile != null) 'entry_file': entryFile,
        if (styleFile != null) 'style_file': styleFile,
        if (fileChecksums.isNotEmpty) 'file_checksums': fileChecksums,
      };
}

/// Metadata persisted on disk inside `<documents>/campus_map/active/manifest.json`.
@immutable
class LocalMapManifest {
  const LocalMapManifest({
    required this.bundleId,
    required this.version,
    required this.campusName,
    required this.renderFormat,
    required this.bounds,
    required this.center,
    required this.installedAtIso,
    required this.activeDirPath,
    required this.entryFileName,
    this.styleFileName,
    this.hasGlyphsDir = false,
    this.remoteUpdatedAt = '',
    this.zipSha256 = '',
    this.fileChecksums = const <String, String>{},
  });

  final String bundleId;
  final int version;
  final String campusName;
  final MapRenderFormat renderFormat;
  final MapBundleBounds bounds;
  final MapGeoPoint center;
  final String installedAtIso;
  final String activeDirPath;
  final String entryFileName;
  final String? styleFileName;
  final bool hasGlyphsDir;
  final String remoteUpdatedAt;
  final String zipSha256;
  final Map<String, String> fileChecksums;

  String get entryFilePath => '$activeDirPath/$entryFileName';
  String? get styleFilePath =>
      styleFileName == null ? null : '$activeDirPath/$styleFileName';
  String get glyphsDirPath => '$activeDirPath/glyphs';

  factory LocalMapManifest.fromRemote({
    required RemoteMapManifest remote,
    required String activeDirPath,
    required String entryFileName,
    String? styleFileName,
    required bool hasGlyphsDir,
  }) {
    return LocalMapManifest(
      bundleId: remote.bundleId,
      version: remote.version,
      campusName: remote.campusName,
      renderFormat: remote.renderFormat,
      bounds: remote.bounds,
      center: remote.center,
      installedAtIso: DateTime.now().toUtc().toIso8601String(),
      activeDirPath: activeDirPath,
      entryFileName: entryFileName,
      styleFileName: styleFileName,
      hasGlyphsDir: hasGlyphsDir,
      remoteUpdatedAt: remote.updatedAt,
      zipSha256: remote.sha256,
      fileChecksums: remote.fileChecksums,
    );
  }

  factory LocalMapManifest.fromJson(
    Map<String, dynamic> json, {
    required String activeDirPath,
    required String resolvedEntryFile,
    String? resolvedStyleFile,
    required bool hasGlyphsDir,
  }) {
    final bounds = MapBundleBounds.fromJson(
      json['bounds'] as Map<String, dynamic>,
    );
    final centerJson = json['center'] as Map<String, dynamic>?;
    final center = centerJson != null
        ? MapGeoPoint.fromJson(centerJson)
        : MapGeoPoint(lat: bounds.centerLat, lng: bounds.centerLng);

    final rawChecksums = json['file_checksums'] ?? json['files'];
    final checksums = <String, String>{};
    if (rawChecksums is Map<String, dynamic>) {
      for (final entry in rawChecksums.entries) {
        final v = entry.value;
        if (v is String && v.trim().isNotEmpty) {
          checksums[entry.key] = v.trim().toLowerCase();
        } else if (v is Map<String, dynamic> && v['sha256'] != null) {
          checksums[entry.key] = v['sha256'].toString().trim().toLowerCase();
        }
      }
    }

    return LocalMapManifest(
      bundleId: json['bundle_id']?.toString() ?? 'campus_map',
      version: (json['version'] as num?)?.toInt() ?? 1,
      campusName: json['campus_name']?.toString() ?? 'Campus',
      renderFormat: MapRenderFormat.fromString(
        json['render_format']?.toString(),
      ),
      bounds: bounds,
      center: center,
      installedAtIso: json['installed_at']?.toString() ??
          json['built_at']?.toString() ??
          '',
      activeDirPath: activeDirPath,
      entryFileName: resolvedEntryFile,
      styleFileName: resolvedStyleFile,
      hasGlyphsDir: hasGlyphsDir,
      remoteUpdatedAt: json['remote_updated_at']?.toString() ??
          json['updated_at']?.toString() ??
          '',
      zipSha256: json['zip_sha256']?.toString() ??
          json['sha256']?.toString() ??
          '',
      fileChecksums: checksums,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'bundle_id': bundleId,
        'version': version,
        'campus_name': campusName,
        'render_format': renderFormat.wireValue,
        'bounds': bounds.toJson(),
        'center': center.toJson(),
        'installed_at': installedAtIso,
        'entry_file': entryFileName,
        if (styleFileName != null) 'style_file': styleFileName,
        'remote_updated_at': remoteUpdatedAt,
        'zip_sha256': zipSha256,
        if (fileChecksums.isNotEmpty) 'file_checksums': fileChecksums,
      };
}

/// Searchable campus venue/building shipped in `venues.json`.
@immutable
class CampusVenue {
  const CampusVenue({
    required this.venueId,
    required this.name,
    required this.category,
    required this.lat,
    required this.lng,
    this.altName,
    this.nodeId,
    this.priority = 0,
  });

  final String venueId;
  final String name;
  final String category;
  final double lat;
  final double lng;
  final String? altName;
  final String? nodeId;
  final int priority;

  factory CampusVenue.fromJson(Map<String, dynamic> json) {
    final rawAlt = json['alt_name']?.toString().trim();
    return CampusVenue(
      venueId: json['venue_id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      category: json['category']?.toString() ?? 'other',
      lat: (json['lat'] as num).toDouble(),
      lng: (json['lng'] as num).toDouble(),
      altName: (rawAlt != null && rawAlt.isNotEmpty) ? rawAlt : null,
      nodeId: json['node_id']?.toString(),
      priority: (json['priority'] as num?)?.toInt() ?? 0,
    );
  }
}

/// On-disk installation state discovered before any network call.
enum LocalMapStatus { notInstalled, installed, corrupted }

@immutable
class LocalMapInspection {
  const LocalMapInspection({
    required this.status,
    this.manifest,
    this.diskUsageBytes = 0,
    this.partialBytes = 0,
    this.reason,
  });

  final LocalMapStatus status;
  final LocalMapManifest? manifest;
  final int diskUsageBytes;
  final int partialBytes;
  final String? reason;
}

/// High-level lifecycle stage for the offline campus map screen.
enum MapDownloadStage {
  idle,
  checking,
  notInstalled,
  downloading,
  verifying,
  extracting,
  ready,
  cancelled,
  error,
}

/// Immutable UI state managed by `CampusMapController`.
@immutable
class MapDownloadState {
  const MapDownloadState({
    this.stage = MapDownloadStage.idle,
    this.localManifest,
    this.remoteManifest,
    this.venues = const <CampusVenue>[],
    this.navGraph,
    this.progress = 0.0,
    this.receivedBytes = 0,
    this.totalBytes = 0,
    this.diskUsageBytes = 0,
    this.isCheckingForUpdate = false,
    this.isUpdatingInPlace = false,
    this.errorMessage,
    this.canRetry = true,
  });

  final MapDownloadStage stage;
  final LocalMapManifest? localManifest;
  final RemoteMapManifest? remoteManifest;
  final List<CampusVenue> venues;
  final CampusNavGraph? navGraph;
  final double progress;
  final int receivedBytes;
  final int totalBytes;
  final int diskUsageBytes;
  final bool isCheckingForUpdate;

  /// True when downloading/installing an update while an older local map is
  /// already installed (so the user can still view the existing map if desired).
  final bool isUpdatingInPlace;
  final String? errorMessage;
  final bool canRetry;

  bool get hasLocalMap => localManifest != null;

  bool get hasUpdateAvailable =>
      localManifest != null &&
      remoteManifest != null &&
      remoteManifest!.version > localManifest!.version;

  bool get isBusy =>
      stage == MapDownloadStage.checking ||
      stage == MapDownloadStage.downloading ||
      stage == MapDownloadStage.verifying ||
      stage == MapDownloadStage.extracting;

  /// Smart multi-stage venue matcher that resolves event location strings
  /// (e.g. `"ALC"`, `"NAB 101"`, `"Main Auditorium · Hall B"`, `"2nd Gate"`,
  /// or exact `venue_id`) against the installed [venues] list.
  CampusVenue? findVenue(String? query) => findMatchingVenue(venues, query);

  static CampusVenue? findMatchingVenue(
    List<CampusVenue> venues,
    String? query,
  ) {
    if (query == null || query.trim().isEmpty || venues.isEmpty) return null;
    final trimmed = query.trim();

    // 1. Exact venue_id match.
    for (final v in venues) {
      if (v.venueId == trimmed) return v;
    }

    // Strip room/floor suffixes like "· Hall B", "- Room 101", "(Main Gate)".
    final primarySegment = trimmed.split(RegExp(r'\s*[·|/+]\s*')).first.trim();
    final normQuery = _normalizeVenueText(trimmed);
    final normPrimary = _normalizeVenueText(primarySegment);
    if (normQuery.isEmpty) return null;

    // 2. Exact normalized name or alt_name match.
    for (final v in venues) {
      final normName = _normalizeVenueText(v.name);
      final normAlt = v.altName != null ? _normalizeVenueText(v.altName!) : '';
      if (normName == normQuery ||
          normName == normPrimary ||
          (normAlt.isNotEmpty &&
              (normAlt == normQuery || normAlt == normPrimary))) {
        return v;
      }
    }

    // 3. Common NITW alias / abbreviation lookup.
    final queryTokens = _venueTokens(primarySegment);
    final expandedTokens = _expandVenueAliases(queryTokens);

    // 4. Scored fuzzy match (substring + token overlap + priority tie-breaker).
    CampusVenue? best;
    var bestScore = 0.0;

    for (final v in venues) {
      final normName = _normalizeVenueText(v.name);
      final normAlt = v.altName != null ? _normalizeVenueText(v.altName!) : '';
      final nameTokens = _venueTokens(v.name);
      final altTokens = v.altName != null ? _venueTokens(v.altName!) : <String>{};
      final allVenueTokens = <String>{...nameTokens, ...altTokens};

      var score = 0.0;

      if (normPrimary.length >= 3 &&
          (normName.contains(normPrimary) ||
              (normAlt.isNotEmpty && normAlt.contains(normPrimary)))) {
        score = 80.0 - (normName.length - normPrimary.length).abs() * 0.2;
      } else if (normName.length >= 4 && normQuery.contains(normName)) {
        score = 72.0 + normName.length * 0.2;
      } else if (normAlt.length >= 4 && normQuery.contains(normAlt)) {
        score = 70.0 + normAlt.length * 0.2;
      }

      if (expandedTokens.isNotEmpty && allVenueTokens.isNotEmpty) {
        var matched = 0;
        for (final t in expandedTokens) {
          if (allVenueTokens.contains(t)) {
            matched++;
          } else if (t.length >= 4 &&
              allVenueTokens.any((vt) => vt.startsWith(t) || t.startsWith(vt))) {
            matched++;
          }
        }
        if (matched > 0) {
          final recall = matched / queryTokens.length.clamp(1, 100);
          final tokenScore = matched * 20.0 + recall * 30.0;
          if (tokenScore > score) score = tokenScore;
        }
      }

      // Small priority tie-breaker (priority 1 = highest landmark).
      if (score > 0) {
        final prioBonus = v.priority > 0 ? (7 - v.priority.clamp(1, 6)) * 0.8 : 0.0;
        score += prioBonus;
      }

      if (score > bestScore && score >= 28.0) {
        bestScore = score;
        best = v;
      }
    }

    return best;
  }

  static String _normalizeVenueText(String raw) {
    return raw
        .toLowerCase()
        .replaceAll(RegExp(r'\bnitw\b|\bnit\s+warangal\b'), ' ')
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static Set<String> _venueTokens(String raw) {
    const stopWords = <String>{
      'the', 'of', 'and', 'at', 'in', 'near', 'hall', 'room', 'floor',
      'nitw', 'nit', 'warangal', 'campus', 'block', 'main',
    };
    return _normalizeVenueText(raw)
        .split(' ')
        .where((t) => t.isNotEmpty && !stopWords.contains(t))
        .toSet();
  }

  static Set<String> _expandVenueAliases(Set<String> tokens) {
    final out = <String>{...tokens};
    const aliases = <String, List<String>>{
      'audi': <String>['auditorium'],
      'amphi': <String>['amphitheater', 'amphitheatre'],
      'lib': <String>['library'],
      'nab': <String>['new', 'academic', 'building'],
      'alc': <String>['ambedkar', 'learning', 'center'],
      'cse': <String>['computer', 'science'],
      'ece': <String>['electronics', 'communication'],
      'eee': <String>['electrical', 'electronics'],
      'mech': <String>['mechanical'],
      'chem': <String>['chemical'],
      'meta': <String>['metallurgical'],
      'admin': <String>['administrative'],
      'ig': <String>['innovation', 'garage'],
      'sac': <String>['student', 'activity', 'center'],
      'lhc': <String>['lecture', 'hall', 'complex'],
      'ifc': <String>['food', 'court'],
      'dispensary': <String>['hospital', 'health'],
    };
    for (final t in tokens) {
      final extra = aliases[t];
      if (extra != null) out.addAll(extra);
    }
    return out;
  }

  MapDownloadState copyWith({
    MapDownloadStage? stage,
    LocalMapManifest? localManifest,
    bool clearLocalManifest = false,
    RemoteMapManifest? remoteManifest,
    bool clearRemoteManifest = false,
    List<CampusVenue>? venues,
    CampusNavGraph? navGraph,
    bool clearNavGraph = false,
    double? progress,
    int? receivedBytes,
    int? totalBytes,
    int? diskUsageBytes,
    bool? isCheckingForUpdate,
    bool? isUpdatingInPlace,
    String? errorMessage,
    bool clearError = false,
    bool? canRetry,
  }) {
    return MapDownloadState(
      stage: stage ?? this.stage,
      localManifest:
          clearLocalManifest ? null : (localManifest ?? this.localManifest),
      remoteManifest:
          clearRemoteManifest ? null : (remoteManifest ?? this.remoteManifest),
      venues: venues ?? this.venues,
      navGraph: clearNavGraph ? null : (navGraph ?? this.navGraph),
      progress: progress ?? this.progress,
      receivedBytes: receivedBytes ?? this.receivedBytes,
      totalBytes: totalBytes ?? this.totalBytes,
      diskUsageBytes: diskUsageBytes ?? this.diskUsageBytes,
      isCheckingForUpdate: isCheckingForUpdate ?? this.isCheckingForUpdate,
      isUpdatingInPlace: isUpdatingInPlace ?? this.isUpdatingInPlace,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      canRetry: canRetry ?? this.canRetry,
    );
  }
}

/// Human-readable byte formatter (`89 KB`, `2.4 MB`, etc.).
String formatByteSize(int bytes) {
  if (bytes <= 0) return '0 KB';
  if (bytes < 1024) return '$bytes B';
  final kb = bytes / 1024;
  if (kb < 1024) return '${kb.toStringAsFixed(kb >= 100 ? 0 : 1)} KB';
  final mb = kb / 1024;
  return '${mb.toStringAsFixed(mb >= 10 ? 1 : 2)} MB';
}
