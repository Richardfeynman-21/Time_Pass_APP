import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/cache/local_cache_store.dart';

/// Rolling 24-hour confession publishing quota constants.
abstract final class ConfessionQuotaConfig {
  static const int maxPerWindow = 3;
  static const Duration windowDuration = Duration(hours: 24);
  static const String storageKey = 'confession_quota_timestamps_v1';
}

/// Snapshot of a user's remaining confession quota inside the rolling 24h window.
@immutable
class ConfessionQuotaStatus {
  const ConfessionQuotaStatus({
    required this.activeTimestampsMs,
    required this.maxPerWindow,
    required this.windowDuration,
    required this.evaluatedAtMs,
  });

  final List<int> activeTimestampsMs;
  final int maxPerWindow;
  final Duration windowDuration;
  final int evaluatedAtMs;

  int get usedCount => activeTimestampsMs.length;

  int get remainingCount =>
      (maxPerWindow - usedCount).clamp(0, maxPerWindow);

  bool get isLimitReached => usedCount >= maxPerWindow;

  /// Oldest active confession timestamp inside the current 24h window.
  DateTime? get firstTimestampAt => activeTimestampsMs.isEmpty
      ? null
      : DateTime.fromMillisecondsSinceEpoch(activeTimestampsMs.first);

  /// Moment when the oldest active confession drops out of the 24h window.
  DateTime? get nextSlotAt => activeTimestampsMs.isEmpty
      ? null
      : DateTime.fromMillisecondsSinceEpoch(
          activeTimestampsMs.first + windowDuration.inMilliseconds,
        );

  /// Remaining wait time until the next posting slot frees up (zero if open).
  Duration get timeUntilNextSlot {
    if (!isLimitReached || activeTimestampsMs.isEmpty) return Duration.zero;
    final expiresAtMs = activeTimestampsMs.first + windowDuration.inMilliseconds;
    final diffMs = expiresAtMs - evaluatedAtMs;
    if (diffMs <= 0) return Duration.zero;
    return Duration(milliseconds: diffMs);
  }

  String get formattedTimeUntilNextSlot =>
      formatQuotaCountdown(timeUntilNextSlot);

  /// Formats a duration concisely (e.g. `23h 45m`, `12m`, `< 1m`).
  static String formatQuotaCountdown(Duration duration) {
    if (duration <= Duration.zero) return 'now';
    final totalMinutes = duration.inMinutes;
    if (totalMinutes < 1) return '< 1m';
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours > 0 && minutes > 0) return '${hours}h ${minutes}m';
    if (hours > 0) return '${hours}h';
    return '${minutes}m';
  }
}

/// Tracks confession submission timestamps locally in a user-scoped rolling
/// 24-hour window and automatically deletes expired timestamps.
class ConfessionQuotaTracker {
  ConfessionQuotaTracker({
    required this.cacheStore,
    this.maxPerWindow = ConfessionQuotaConfig.maxPerWindow,
    this.windowDuration = ConfessionQuotaConfig.windowDuration,
    this.storageKey = ConfessionQuotaConfig.storageKey,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final LocalCacheStore cacheStore;
  final int maxPerWindow;
  final Duration windowDuration;
  final String storageKey;
  final DateTime Function() _clock;

  /// Reads active timestamps, prunes & deletes entries older than 24 hours,
  /// and returns the current [ConfessionQuotaStatus].
  Future<ConfessionQuotaStatus> getStatus() async {
    final nowMs = _clock().millisecondsSinceEpoch;
    final raw = _readRawTimestamps();
    final active = _prune(raw, nowMs);

    if (active.isEmpty && raw.isNotEmpty) {
      await cacheStore.remove(storageKey, userScoped: true);
    } else if (active.length != raw.length) {
      await cacheStore.writeJson(storageKey, active, userScoped: true);
    }

    return ConfessionQuotaStatus(
      activeTimestampsMs: active,
      maxPerWindow: maxPerWindow,
      windowDuration: windowDuration,
      evaluatedAtMs: nowMs,
    );
  }

  /// Synchronous read + lazy cleanup for initial Riverpod `build()`.
  ConfessionQuotaStatus readStatusSync() {
    final nowMs = _clock().millisecondsSinceEpoch;
    final raw = _readRawTimestamps();
    final active = _prune(raw, nowMs);

    if (active.isEmpty && raw.isNotEmpty) {
      unawaited(cacheStore.remove(storageKey, userScoped: true));
    } else if (active.length != raw.length) {
      unawaited(cacheStore.writeJson(storageKey, active, userScoped: true));
    }

    return ConfessionQuotaStatus(
      activeTimestampsMs: active,
      maxPerWindow: maxPerWindow,
      windowDuration: windowDuration,
      evaluatedAtMs: nowMs,
    );
  }

  /// Records a successful confession submission and persists the pruned list.
  Future<ConfessionQuotaStatus> recordSubmission() async {
    final nowMs = _clock().millisecondsSinceEpoch;
    final active = _prune(_readRawTimestamps(), nowMs)..add(nowMs);
    active.sort();
    await cacheStore.writeJson(storageKey, active, userScoped: true);

    return ConfessionQuotaStatus(
      activeTimestampsMs: active,
      maxPerWindow: maxPerWindow,
      windowDuration: windowDuration,
      evaluatedAtMs: nowMs,
    );
  }

  /// Aligns local state when the backend rejects a confession with `429`
  /// (e.g. if the user posted on another device or cleared local cache).
  Future<ConfessionQuotaStatus> markLimitReachedFromServer({
    Duration? retryAfter,
  }) async {
    final nowMs = _clock().millisecondsSinceEpoch;
    final active = _prune(_readRawTimestamps(), nowMs);
    final syntheticBaseMs = retryAfter != null && retryAfter > Duration.zero
        ? nowMs - (windowDuration.inMilliseconds - retryAfter.inMilliseconds)
        : nowMs;
    while (active.length < maxPerWindow) {
      active.add(syntheticBaseMs);
    }
    active.sort();
    await cacheStore.writeJson(storageKey, active, userScoped: true);

    return ConfessionQuotaStatus(
      activeTimestampsMs: active,
      maxPerWindow: maxPerWindow,
      windowDuration: windowDuration,
      evaluatedAtMs: nowMs,
    );
  }

  /// Clears stored timestamps for the active user scope.
  Future<void> clear() => cacheStore.remove(storageKey, userScoped: true);

  List<int> _readRawTimestamps() {
    final entry = cacheStore.readJson<List<int>>(
      storageKey,
      userScoped: true,
      parser: (data) {
        if (data is List<dynamic>) {
          return data
              .whereType<num>()
              .map((n) => n.toInt())
              .toList(growable: true);
        }
        return <int>[];
      },
    );
    return entry?.value ?? <int>[];
  }

  List<int> _prune(List<int> timestamps, int nowMs) {
    final cutoffMs = nowMs - windowDuration.inMilliseconds;
    final valid = timestamps
        .where((ts) => ts > cutoffMs && ts <= nowMs + const Duration(minutes: 5).inMilliseconds)
        .toList(growable: true)
      ..sort();
    return valid;
  }
}
