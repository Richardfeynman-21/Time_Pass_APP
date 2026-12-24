import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/core/cache/local_cache_store.dart';
import 'package:trashly/features/confessions/domain/services/confession_quota_tracker.dart';

void main() {
  group('ConfessionQuotaTracker', () {
    late MemoryKeyValueBackend backend;
    late PrefsLocalCacheStore cache;
    late DateTime now;
    late ConfessionQuotaTracker tracker;

    setUp(() {
      backend = MemoryKeyValueBackend();
      cache = PrefsLocalCacheStore(backend)..setUserScope('user_a');
      now = DateTime.utc(2026, 12, 24, 12, 0);
      tracker = ConfessionQuotaTracker(
        cacheStore: cache,
        clock: () => now,
      );
    });

    test('starts with 3 remaining confessions and zero used', () async {
      final status = await tracker.getStatus();
      expect(status.usedCount, 0);
      expect(status.remainingCount, 3);
      expect(status.isLimitReached, isFalse);
      expect(status.firstTimestampAt, isNull);
    });

    test('allows 3 submissions within 24h and blocks the 4th with countdown',
        () async {
      await tracker.recordSubmission();
      now = now.add(const Duration(hours: 2));
      await tracker.recordSubmission();
      now = now.add(const Duration(hours: 3));
      final third = await tracker.recordSubmission();

      expect(third.usedCount, 3);
      expect(third.remainingCount, 0);
      expect(third.isLimitReached, isTrue);
      // Oldest submission was 5 hours ago, so 19 hours remain.
      expect(third.timeUntilNextSlot, const Duration(hours: 19));
      expect(third.formattedTimeUntilNextSlot, '19h');
    });

    test('deletes expired timestamps automatically after 24 hours', () async {
      await tracker.recordSubmission();
      now = now.add(const Duration(hours: 1));
      await tracker.recordSubmission();
      now = now.add(const Duration(hours: 1));
      await tracker.recordSubmission();

      // Advance 22h + 1m past the 3rd post (24h + 1m past the 1st post).
      now = now.add(const Duration(hours: 22, minutes: 1));
      final afterFirstExpires = await tracker.getStatus();
      expect(afterFirstExpires.usedCount, 2);
      expect(afterFirstExpires.remainingCount, 1);
      expect(afterFirstExpires.isLimitReached, isFalse);

      // Advance 2h more so all 3 expire and storage key is removed.
      now = now.add(const Duration(hours: 2));
      final afterAllExpire = await tracker.getStatus();
      expect(afterAllExpire.usedCount, 0);
      expect(afterAllExpire.remainingCount, 3);
      expect(backend.getKeys(), isEmpty);
    });

    test('isolates quota per user scope', () async {
      await tracker.recordSubmission();
      await tracker.recordSubmission();
      await tracker.recordSubmission();
      expect((await tracker.getStatus()).isLimitReached, isTrue);

      cache.setUserScope('user_b');
      final otherUserStatus = await tracker.getStatus();
      expect(otherUserStatus.usedCount, 0);
      expect(otherUserStatus.remainingCount, 3);
      expect(otherUserStatus.isLimitReached, isFalse);
    });

    test('markLimitReachedFromServer backfills slots when backend returns 429',
        () async {
      await tracker.recordSubmission();
      final synced = await tracker.markLimitReachedFromServer(
        retryAfter: const Duration(hours: 6, minutes: 30),
      );
      expect(synced.usedCount, 3);
      expect(synced.isLimitReached, isTrue);
      expect(synced.remainingCount, 0);
      expect(synced.formattedTimeUntilNextSlot, '6h 30m');
    });

    test('formats countdown cleanly for minutes and sub-minute values', () {
      expect(
        ConfessionQuotaStatus.formatQuotaCountdown(
          const Duration(hours: 2, minutes: 15),
        ),
        '2h 15m',
      );
      expect(
        ConfessionQuotaStatus.formatQuotaCountdown(const Duration(minutes: 9)),
        '9m',
      );
      expect(
        ConfessionQuotaStatus.formatQuotaCountdown(const Duration(seconds: 40)),
        '< 1m',
      );
      expect(
        ConfessionQuotaStatus.formatQuotaCountdown(Duration.zero),
        'now',
      );
    });
  });
}
