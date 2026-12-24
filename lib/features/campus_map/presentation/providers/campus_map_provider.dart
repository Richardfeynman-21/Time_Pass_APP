import 'dart:async' show unawaited;

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../data/api_map_remote_service.dart';
import '../../data/file_map_local_store.dart';
import '../../domain/models/campus_map_models.dart';
import '../../domain/services/campus_map_services.dart';

/// Provides the backend API service for discovering & streaming map bundles.
final campusMapRemoteServiceProvider = Provider<MapRemoteService>((ref) {
  return ApiMapRemoteService(apiClient: ref.watch(apiClientProvider));
});

/// Provides the permanent on-device map store under app documents directory.
final campusMapLocalStoreProvider = Provider<MapLocalStore>((ref) {
  return FileMapLocalStore();
});

/// Manages local-first startup, remote manifest discovery, resumable downloads,
/// SHA-256 verification, atomic installs, silent update checks, and deletion.
class CampusMapController extends Notifier<MapDownloadState> {
  CancelToken? _activeCancelToken;
  bool _initialized = false;

  @override
  MapDownloadState build() {
    ref.onDispose(() {
      _activeCancelToken?.cancel('Controller disposed');
      _activeCancelToken = null;
    });
    return const MapDownloadState();
  }

  /// Inspects local disk first. If a valid offline map is already installed,
  /// transitions directly to `ready` and triggers a silent background update check.
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    _initialized = true;
    await inspectAndCheck();
  }

  /// Re-inspects local storage and queries the backend for metadata without
  /// ever blocking an already-installed offline map.
  Future<void> inspectAndCheck() async {
    final store = ref.read(campusMapLocalStoreProvider);
    state = state.copyWith(
      stage: MapDownloadStage.checking,
      clearError: true,
    );

    final inspection = await store.inspectLocalState();
    if (!ref.mounted) return;

    if (inspection.status == LocalMapStatus.installed &&
        inspection.manifest != null) {
      final venues = await store.readVenues();
      final graph = await store.readGraph();
      if (!ref.mounted) return;
      state = state.copyWith(
        stage: MapDownloadStage.ready,
        localManifest: inspection.manifest,
        venues: venues,
        navGraph: graph,
        diskUsageBytes: inspection.diskUsageBytes,
        progress: 1.0,
        receivedBytes: 0,
        totalBytes: 0,
        isUpdatingInPlace: false,
        clearError: true,
      );
      unawaited(checkForUpdate(silent: true));
      return;
    }

    // Not installed or corrupted locally: surface partial download info and
    // try fetching the latest remote manifest so the user can see size/version.
    state = state.copyWith(
      stage: MapDownloadStage.notInstalled,
      clearLocalManifest: true,
      venues: const <CampusVenue>[],
      clearNavGraph: true,
      diskUsageBytes: 0,
      receivedBytes: inspection.partialBytes,
      progress: 0.0,
      isUpdatingInPlace: false,
      errorMessage: inspection.status == LocalMapStatus.corrupted
          ? 'Local map data was incomplete. Download again to repair.'
          : null,
    );
    await checkForUpdate(silent: true);
  }

  /// Queries `GET /campus/map/manifest`. Silently ignores network errors when
  /// [silent] is `true` so offline users are never interrupted.
  Future<bool> checkForUpdate({bool silent = false}) async {
    if (state.isCheckingForUpdate) return false;
    final remoteService = ref.read(campusMapRemoteServiceProvider);
    state = state.copyWith(isCheckingForUpdate: true);

    try {
      final remote = await remoteService.fetchLatestManifest();
      if (!ref.mounted) return false;

      final currentProgress = state.localManifest == null &&
              state.receivedBytes > 0 &&
              remote.sizeBytes > 0
          ? (state.receivedBytes / remote.sizeBytes).clamp(0.0, 0.99)
          : state.progress;

      state = state.copyWith(
        remoteManifest: remote,
        totalBytes: state.stage == MapDownloadStage.notInstalled
            ? remote.sizeBytes
            : state.totalBytes,
        progress: currentProgress,
        isCheckingForUpdate: false,
      );
      return state.hasUpdateAvailable;
    } catch (error) {
      if (!ref.mounted) return false;
      state = state.copyWith(isCheckingForUpdate: false);
      if (!silent && !state.hasLocalMap) {
        state = state.copyWith(
          stage: MapDownloadStage.error,
          errorMessage: _friendlyErrorMessage(error),
          canRetry: true,
        );
      }
      return false;
    }
  }

  /// Downloads (or resumes), verifies SHA-256, extracts, validates, and
  /// atomically installs the latest campus map bundle from the backend API.
  Future<void> startOrResumeDownload({bool forceFresh = false}) async {
    if (state.isBusy && state.stage != MapDownloadStage.checking) return;

    final remoteService = ref.read(campusMapRemoteServiceProvider);
    final store = ref.read(campusMapLocalStoreProvider);
    final updatingInPlace = state.hasLocalMap;
    final cancelToken = CancelToken();
    _activeCancelToken = cancelToken;

    state = state.copyWith(
      stage: MapDownloadStage.downloading,
      isUpdatingInPlace: updatingInPlace,
      clearError: true,
      canRetry: true,
    );

    RemoteMapManifest? targetManifest = state.remoteManifest;
    try {
      if (targetManifest == null || forceFresh) {
        targetManifest = await remoteService.fetchLatestManifest(
          cancelToken: cancelToken,
        );
        if (!ref.mounted) return;
        state = state.copyWith(
          remoteManifest: targetManifest,
          totalBytes: targetManifest.sizeBytes,
        );
      }

      if (forceFresh) {
        await store.deletePartialFile(
          targetManifest.bundleId,
          targetManifest.version,
        );
      }

      final partPath = await store.resolvePartFilePath(
        targetManifest.bundleId,
        targetManifest.version,
      );

      final downloaded = await remoteService.downloadBundle(
        manifest: targetManifest,
        targetPartPath: partPath,
        cancelToken: cancelToken,
        onProgress: (received, total) {
          if (!ref.mounted) return;
          final pct = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
          state = state.copyWith(
            stage: MapDownloadStage.downloading,
            progress: pct,
            receivedBytes: received,
            totalBytes: total,
          );
        },
      );
      if (!ref.mounted) return;

      // Verify archive SHA-256 checksum off the UI thread.
      state = state.copyWith(
        stage: MapDownloadStage.verifying,
        progress: 1.0,
        receivedBytes: downloaded.totalBytes,
        totalBytes: downloaded.totalBytes,
      );
      await store.verifyChecksum(
        filePath: downloaded.filePath,
        expectedSha256: targetManifest.sha256,
      );
      if (!ref.mounted) return;

      // Extract in background isolate and swap into active/ atomically.
      state = state.copyWith(
        stage: MapDownloadStage.extracting,
        progress: 1.0,
      );
      final installed = await store.extractAndSwapAtomically(
        zipPath: downloaded.filePath,
        manifest: targetManifest,
      );
      final venues = await store.readVenues();
      final graph = await store.readGraph();
      final diskUsage = await store.getDiskUsageBytes();
      if (!ref.mounted) return;

      state = state.copyWith(
        stage: MapDownloadStage.ready,
        localManifest: installed,
        remoteManifest: targetManifest,
        venues: venues,
        navGraph: graph,
        diskUsageBytes: diskUsage,
        progress: 1.0,
        receivedBytes: 0,
        totalBytes: 0,
        isUpdatingInPlace: false,
        clearError: true,
      );
    } on MapDownloadCancelledException catch (e) {
      if (!ref.mounted) return;
      final pct = (targetManifest != null && targetManifest.sizeBytes > 0)
          ? (e.partialBytes / targetManifest.sizeBytes).clamp(0.0, 0.99)
          : state.progress;
      state = state.copyWith(
        stage: updatingInPlace
            ? MapDownloadStage.ready
            : MapDownloadStage.cancelled,
        receivedBytes: e.partialBytes,
        totalBytes: targetManifest?.sizeBytes ?? state.totalBytes,
        progress: pct,
        isUpdatingInPlace: false,
        clearError: true,
      );
    } on MapChecksumMismatchException {
      if (!ref.mounted) return;
      state = state.copyWith(
        stage: updatingInPlace ? MapDownloadStage.ready : MapDownloadStage.error,
        receivedBytes: 0,
        progress: 0.0,
        isUpdatingInPlace: false,
        errorMessage: 'Downloaded map failed integrity check. Tap Retry to re-download.',
        canRetry: true,
      );
    } catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        stage: updatingInPlace ? MapDownloadStage.ready : MapDownloadStage.error,
        isUpdatingInPlace: false,
        errorMessage: _friendlyErrorMessage(error),
        canRetry: true,
      );
    } finally {
      if (identical(_activeCancelToken, cancelToken)) {
        _activeCancelToken = null;
      }
    }
  }

  /// Cancels an active download while preserving the `.part` file for resume.
  void cancelDownload() {
    _activeCancelToken?.cancel('Cancelled by user');
  }

  /// Dismisses a non-fatal error while keeping the existing offline map active.
  void dismissError() {
    state = state.copyWith(
      clearError: true,
      stage: state.hasLocalMap
          ? MapDownloadStage.ready
          : MapDownloadStage.notInstalled,
    );
  }

  /// Deletes all locally stored map bundles and returns to `notInstalled`.
  Future<void> removeOfflineMap() async {
    _activeCancelToken?.cancel('Map deleted');
    final store = ref.read(campusMapLocalStoreProvider);
    await store.deleteLocalMap();
    if (!ref.mounted) return;
    state = MapDownloadState(
      stage: MapDownloadStage.notInstalled,
      remoteManifest: state.remoteManifest,
      totalBytes: state.remoteManifest?.sizeBytes ?? 0,
    );
  }

  String _friendlyErrorMessage(Object error) {
    if (error is ApiException) return error.message;
    if (error is MapBundleCorruptedException) return error.message;
    return 'Could not download campus map. Check your connection and retry.';
  }
}

final campusMapControllerProvider =
    NotifierProvider<CampusMapController, MapDownloadState>(
  CampusMapController.new,
);
