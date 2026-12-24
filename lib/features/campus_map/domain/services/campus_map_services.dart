import 'package:dio/dio.dart';

import '../models/campus_map_models.dart';
import 'campus_a_star_router.dart';

/// Progress callback reporting raw byte counts for streaming downloads.
typedef MapDownloadProgressCallback = void Function(
  int receivedBytes,
  int totalBytes,
);

/// Result emitted once [MapRemoteService.downloadBundle] finishes writing the
/// complete archive to disk.
class DownloadedBundleFile {
  const DownloadedBundleFile({
    required this.filePath,
    required this.totalBytes,
    required this.resumed,
  });

  final String filePath;
  final int totalBytes;
  final bool resumed;
}

/// Thrown when the user cancels an active map bundle download.
class MapDownloadCancelledException implements Exception {
  const MapDownloadCancelledException([this.partialBytes = 0]);
  final int partialBytes;

  @override
  String toString() => 'MapDownloadCancelledException(partialBytes: $partialBytes)';
}

/// Thrown when the downloaded archive fails SHA-256 verification.
class MapChecksumMismatchException implements Exception {
  const MapChecksumMismatchException({
    required this.expected,
    required this.actual,
  });

  final String expected;
  final String actual;

  @override
  String toString() =>
      'MapChecksumMismatchException(expected: $expected, actual: $actual)';
}

/// Thrown when an extracted map bundle is missing required files or is invalid.
class MapBundleCorruptedException implements Exception {
  const MapBundleCorruptedException(this.message);
  final String message;

  @override
  String toString() => 'MapBundleCorruptedException: $message';
}

/// Backend API contract for discovering and downloading offline campus map bundles.
abstract interface class MapRemoteService {
  /// Fetches metadata for the latest available campus map bundle.
  Future<RemoteMapManifest> fetchLatestManifest({CancelToken? cancelToken});

  /// Streams the bundle archive to [targetPartPath] with HTTP `Range` resume.
  ///
  /// Implementations must drop `Authorization` headers when following
  /// cross-origin redirects (e.g. 302s to pre-signed R2/S3 URLs).
  Future<DownloadedBundleFile> downloadBundle({
    required RemoteMapManifest manifest,
    required String targetPartPath,
    required MapDownloadProgressCallback onProgress,
    CancelToken? cancelToken,
  });
}

/// Local filesystem contract managing permanent storage, integrity checks,
/// atomic installation, and cleanup for offline campus maps.
abstract interface class MapLocalStore {
  /// Checks local disk state without touching the network.
  Future<LocalMapInspection> inspectLocalState();

  /// Reads the currently installed `manifest.json`, or `null` if unavailable.
  Future<LocalMapManifest?> readInstalledManifest();

  /// Reads `venues.json` from the active bundle (returns empty list if absent).
  Future<List<CampusVenue>> readVenues();

  /// Reads `graph.json` from the active bundle for offline A* walking routes.
  Future<CampusNavGraph?> readGraph();

  /// Returns the resumable `.part` path for a given bundle ID & version.
  Future<String> resolvePartFilePath(String bundleId, int version);

  /// Verifies a file's lowercase hex SHA-256 digest against [expectedSha256].
  ///
  /// No-op if [expectedSha256] is empty. Throws [MapChecksumMismatchException]
  /// on mismatch and removes the corrupted file.
  Future<void> verifyChecksum({
    required String filePath,
    required String expectedSha256,
  });

  /// Extracts [zipPath] into a staging directory, validates required files,
  /// writes `manifest.json`, and atomically swaps `staging/` into `active/`.
  ///
  /// Never destroys a previously installed valid bundle on failure.
  Future<LocalMapManifest> extractAndSwapAtomically({
    required String zipPath,
    required RemoteMapManifest manifest,
  });

  /// Computes total disk bytes used by the stored offline map.
  Future<int> getDiskUsageBytes();

  /// Deletes the `.part` file for a specific version (e.g. after corruption).
  Future<void> deletePartialFile(String bundleId, int version);

  /// Deletes all locally stored map bundles, staging files, and partial downloads.
  Future<void> deleteLocalMap();
}
