import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/cache/local_cache_store.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/paginated_result.dart';
import '../../../../core/session/session_provider.dart';
import '../../../feed/domain/models/feed_models.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../../profile/presentation/providers/my_activity_provider.dart';
import '../../domain/models/confession_models.dart';
import '../../domain/services/confession_quota_tracker.dart';
import '../../domain/validators/confession_validator.dart';

/// Riverpod 3 [Notifier] managing Guess Who confessions, inline drawers, and publishing.
class ConfessionsNotifier extends Notifier<ConfessionsState> {
  static const Duration _detailFreshnessWindow = Duration(seconds: 45);

  bool _hasAttemptedLoad = false;
  final Set<String> _loadingDetailIds = <String>{};
  final Map<String, DateTime> _lastDetailFetchedAt = <String, DateTime>{};
  final Set<String> _submittingGuessIds = <String>{};
  bool _isPublishing = false;

  @override
  ConfessionsState build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next == SessionStatus.unauthenticated &&
            prev != null &&
            prev != SessionStatus.unauthenticated) {
          ref.invalidateSelf();
        }
      },
    );
    return const ConfessionsState(confessions: <ConfessionItem>[]);
  }

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    _hydrateConfessionsFromCache();
    await loadConfessions(refresh: true);
  }

  void _hydrateConfessionsFromCache() {
    final entry = ref.read(localCacheStoreProvider).readJson<Map<String, dynamic>>(
      'confessions_page1',
      parser: (data) => Map<String, dynamic>.from(data as Map),
    );
    if (entry == null) return;
    final page =
        PaginatedResult<ConfessionItem>.fromJson(entry.value, ConfessionItem.fromJson);
    if (page.items.isEmpty) return;
    state = state.copyWith(
      confessions: page.items,
      nextCursor: page.nextCursor,
      hasInitialized: true,
      clearErrorMessage: true,
    );
  }

  /// Fetches `GET /confessions?cursor=...&limit=20`.
  Future<void> loadConfessions({bool refresh = true}) async {
    if (refresh) {
      if (state.isLoading) return;
      if (state.confessions.isEmpty) {
        _hydrateConfessionsFromCache();
      }
      state = state.copyWith(isLoading: true, clearErrorMessage: true);
    } else {
      if (!state.hasMore || state.isLoadingMore || state.isLoading) return;
      state = state.copyWith(isLoadingMore: true, clearErrorMessage: true);
    }

    try {
      final json = await ref.read(apiClientProvider).getJson(
        '/confessions',
        queryParameters: <String, dynamic>{
          'limit': 20,
          if (!refresh && state.nextCursor != null) 'cursor': state.nextCursor,
        },
      );
      if (refresh) {
        unawaited(
          ref.read(localCacheStoreProvider).writeJson('confessions_page1', json),
        );
      }
      final page =
          PaginatedResult<ConfessionItem>.fromJson(json, ConfessionItem.fromJson);
      state = state.copyWith(
        confessions: refresh
            ? page.items
            : <ConfessionItem>[...state.confessions, ...page.items],
        nextCursor: page.nextCursor,
        isLoading: false,
        isLoadingMore: false,
        hasInitialized: true,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        hasInitialized: true,
        errorMessage: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        isLoadingMore: false,
        hasInitialized: true,
        errorMessage: 'Could not load confessions. Pull down to retry.',
      );
    }
  }

  Future<void> loadMore() => loadConfessions(refresh: false);

  /// Fetches `GET /confessions/{confessionId}` and `GET /confessions/{confessionId}/guesses`.
  Future<String?> loadConfessionDetail(
    String confessionId, {
    bool force = false,
  }) async {
    final existingIdx =
        state.confessions.indexWhere((c) => c.id == confessionId);
    final lastFetched = _lastDetailFetchedAt[confessionId];
    if (!force &&
        existingIdx >= 0 &&
        lastFetched != null &&
        DateTime.now().difference(lastFetched) < _detailFreshnessWindow) {
      return null;
    }
    if (!_loadingDetailIds.add(confessionId)) return null;
    final cache = ref.read(localCacheStoreProvider);
    if (existingIdx < 0 || state.confessions[existingIdx].guesses.isEmpty) {
      final cachedEntry = cache.readLruEntry<Map<String, dynamic>>(
        'confession_details',
        confessionId,
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if (cachedEntry != null) {
        final detailJson =
            cachedEntry.value['detail'] as Map<String, dynamic>?;
        final guessesJson =
            cachedEntry.value['guesses'] as Map<String, dynamic>?;
        if (detailJson != null && guessesJson != null) {
          _applyConfessionDetailPayloads(
            confessionId: confessionId,
            detailJson: detailJson,
            guessesJson: guessesJson,
          );
        }
      }
    }

    try {
      final api = ref.read(apiClientProvider);
      final detailJson = await api.getJson('/confessions/$confessionId');
      final guessesJson = await api.getJson(
        '/confessions/$confessionId/guesses',
        queryParameters: const <String, dynamic>{'limit': 30},
      );
      if (!ref.mounted) return null;
      _lastDetailFetchedAt[confessionId] = DateTime.now();

      unawaited(
        cache.writeLruEntry(
          'confession_details',
          confessionId,
          <String, dynamic>{
            'detail': detailJson,
            'guesses': guessesJson,
          },
          maxEntries: 20,
        ),
      );

      _applyConfessionDetailPayloads(
        confessionId: confessionId,
        detailJson: detailJson,
        guessesJson: guessesJson,
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not load confession details.';
    } finally {
      _loadingDetailIds.remove(confessionId);
    }
  }

  void _applyConfessionDetailPayloads({
    required String confessionId,
    required Map<String, dynamic> detailJson,
    required Map<String, dynamic> guessesJson,
  }) {
    final item = ConfessionItem.fromJson(detailJson);
    final guessesPage = PaginatedResult<ConfessionGuess>.fromJson(
      guessesJson,
      ConfessionGuess.fromJson,
    );
    final guessCount =
        (guessesJson['guess_count'] as num?)?.toInt() ?? item.guessCount;

    final merged = item.copyWith(
      guessCount: guessCount,
      guesses: guessesPage.items.isNotEmpty ? guessesPage.items : item.guesses,
    );

    final existingIdx =
        state.confessions.indexWhere((c) => c.id == confessionId);
    final updatedList = List<ConfessionItem>.from(state.confessions);
    if (existingIdx >= 0) {
      updatedList[existingIdx] = merged;
    } else {
      updatedList.add(merged);
    }
    state = state.copyWith(confessions: updatedList);
  }

  List<String>? customCluesFor(String confessionId) {
    for (final item in state.confessions) {
      if (item.id == confessionId) {
        return item.customClues;
      }
    }
    return null;
  }

  /// Switches the visible confession category filter chip.
  void setCategory(ConfessionCategory category) {
    if (state.activeCategory == category) return;
    state = state.copyWith(activeCategory: category);
  }

  /// Toggles the inline "Drop a guess" drawer for [confessionId].
  void toggleGuessDrawer(String confessionId) {
    final nextId =
        state.expandedGuessCardId == confessionId ? null : confessionId;
    state = state.copyWith(
      expandedGuessCardId: nextId,
      clearExpandedGuessCardId: nextId == null,
    );
  }

  /// Opens the inline "Drop a guess" drawer for [confessionId].
  void openGuessDrawer(String confessionId) {
    if (state.expandedGuessCardId == confessionId) return;
    state = state.copyWith(expandedGuessCardId: confessionId);
  }

  /// Validates and submits an anonymous guess via `POST /confessions/{id}/guesses`.
  /// Returns a validation/anti-doxx error message if rejected, or `null` on success.
  Future<String?> submitGuess({
    required String confessionId,
    required String rawGuess,
  }) async {
    if (ref.read(sessionProvider).isGenderMissing) {
      return 'Posting guesses is disabled because your account gender is not specified.';
    }
    final error = ConfessionValidator.validateGuess(rawGuess);
    if (error != null) {
      return error;
    }
    if (!_submittingGuessIds.add(confessionId)) {
      return null;
    }

    final trimmed = rawGuess.trim();
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/confessions/$confessionId/guesses',
        data: <String, dynamic>{'guess_text': trimmed},
      );
      if (!ref.mounted) return null;

      final guessJson = response['guess'] as Map<String, dynamic>?;
      final newGuess = guessJson != null
          ? ConfessionGuess.fromJson(guessJson)
          : ConfessionGuess(
              id: 'g_${DateTime.now().microsecondsSinceEpoch}',
              alias: '#Alias',
              guessText: trimmed,
              timeAgo: 'Just now',
            );
      final nextCount = (response['guess_count'] as num?)?.toInt();
      final guessesRemaining = (response['guesses_remaining'] as num?)?.toInt();
      int? updatedGuessCount;

      final updated = state.confessions.map((item) {
        if (item.id != confessionId) return item;
        updatedGuessCount = nextCount ?? (item.guessCount + 1);
        return item.copyWith(
          guessCount: updatedGuessCount,
          guesses: <ConfessionGuess>[newGuess, ...item.guesses],
        );
      }).toList(growable: false);

      state = state.copyWith(confessions: updated);
      if (updatedGuessCount != null) {
        ref.read(feedProvider.notifier).syncGuessCountForConfession(
              confessionId,
              guessCount: updatedGuessCount!,
              guessesRemaining: guessesRemaining,
            );
      }
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not submit guess. Please try again.';
    } finally {
      _submittingGuessIds.remove(confessionId);
    }
  }

  /// Validates and publishes a new anonymous confession via `POST /confessions`.
  Future<String?> publishConfession({
    String confessionTitle = '',
    required String body,
    String firstLetter = '',
    String branch = '',
    List<String>? customClues,
    bool postWithoutClues = false,
  }) async {
    if (ref.read(sessionProvider).isGenderMissing) {
      return 'Posting confessions is disabled because your account gender is not specified.';
    }
    if (_isPublishing) return null;
    final quota = ref.read(confessionQuotaProvider.notifier).readStatusSync();
    if (quota.isLimitReached) {
      return 'Daily limit reached (${quota.maxPerWindow} confessions per 24 hours). '
          'Try again in ${quota.formattedTimeUntilNextSlot}.';
    }
    final trimmedTitle = confessionTitle.trim();
    if (trimmedTitle.isNotEmpty) {
      final titleError = ConfessionValidator.validateClue(trimmedTitle);
      if (titleError != null) {
        return titleError;
      }
    }
    final bodyError = ConfessionValidator.validateBody(body);
    if (bodyError != null) {
      return bodyError;
    }

    String resolvedInitial = '';
    String resolvedBranch = '';
    List<String>? resolvedCustomClues;

    if (postWithoutClues) {
      resolvedCustomClues = const <String>[];
    } else if (customClues != null) {
      final cleaned = <String>[];
      for (final rawClue in customClues) {
        final clue = rawClue.trim();
        if (clue.isEmpty) {
          return 'Enter a clue or remove empty row.';
        }
        final clueError = ConfessionValidator.validateClue(clue);
        if (clueError != null) {
          return clueError;
        }
        cleaned.add(clue);
      }
      resolvedCustomClues = List<String>.unmodifiable(cleaned);
    } else {
      final letterError = ConfessionValidator.validateFirstLetter(firstLetter);
      if (letterError != null) return letterError;
      final branchError = ConfessionValidator.validateBranch(branch);
      if (branchError != null) return branchError;
      resolvedInitial = ConfessionValidator.clampFirstLetter(firstLetter);
      resolvedBranch = branch.trim().toUpperCase();
    }

    _isPublishing = true;
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/confessions',
        data: <String, dynamic>{
          if (trimmedTitle.isNotEmpty) 'confession_title': trimmedTitle,
          'body': body.trim(),
          if (resolvedInitial.isNotEmpty)
            'first_letter_clue': resolvedInitial,
          if (resolvedBranch.isNotEmpty) 'branch_clue': resolvedBranch,
          'custom_clues': postWithoutClues ? null : resolvedCustomClues,
          'post_without_clues': postWithoutClues,
        },
      );
      if (!ref.mounted) return null;

      final confJson = response['confession'] as Map<String, dynamic>?;
      final newItem = confJson != null
          ? ConfessionItem.fromJson(confJson)
          : ConfessionItem.fromJson(response);

      final demotedExisting = state.confessions
          .map((item) => item.copyWith(isFeatured: false))
          .toList(growable: false);

      state = state.copyWith(
        confessions: <ConfessionItem>[newItem, ...demotedExisting],
        activeCategory:
            state.activeCategory != ConfessionCategory.all &&
                    state.activeCategory != newItem.category
                ? ConfessionCategory.all
                : state.activeCategory,
        clearExpandedGuessCardId: true,
      );

      final feedPostJson = response['feed_post'] as Map<String, dynamic>?;
      if (feedPostJson != null) {
        ref
            .read(feedProvider.notifier)
            .prependExternalPost(FeedPost.fromJson(feedPostJson));
      }
      ref.read(myActivityProvider.notifier).invalidateCache();
      await ref.read(confessionQuotaProvider.notifier).recordSubmission();
      return null;
    } on ApiException catch (error) {
      if (error.isRateLimited) {
        await ref
            .read(confessionQuotaProvider.notifier)
            .markLimitReachedFromServer();
      }
      return error.message;
    } catch (_) {
      return 'Could not publish confession. Please try again.';
    } finally {
      _isPublishing = false;
    }
  }

  /// Reports an anonymous confession via `POST /confessions/{id}/report`.
  Future<String?> reportConfession(
    String confessionId, {
    required String reason,
  }) async {
    try {
      await ref.read(apiClientProvider).postJson(
        '/confessions/$confessionId/report',
        data: <String, dynamic>{'reason': reason},
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not submit report. Please try again.';
    }
  }
}

/// Provides the local 24-hour confession quota tracker backed by [LocalCacheStore].
final confessionQuotaTrackerProvider = Provider<ConfessionQuotaTracker>((ref) {
  return ConfessionQuotaTracker(
    cacheStore: ref.watch(localCacheStoreProvider),
  );
});

/// Live state notifier for the user's rolling 24-hour confession limit (3/24h).
class ConfessionQuotaNotifier extends Notifier<ConfessionQuotaStatus> {
  @override
  ConfessionQuotaStatus build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next != prev) {
          ref.invalidateSelf();
        }
      },
    );
    return ref.watch(confessionQuotaTrackerProvider).readStatusSync();
  }

  /// Synchronously re-evaluates and prunes expired timestamps (>24h).
  ConfessionQuotaStatus readStatusSync() {
    final status =
        ref.read(confessionQuotaTrackerProvider).readStatusSync();
    if (ref.mounted) {
      state = status;
    }
    return status;
  }

  /// Re-evaluates and prunes timestamps older than 24 hours from local storage.
  Future<ConfessionQuotaStatus> refresh() async {
    final status = await ref.read(confessionQuotaTrackerProvider).getStatus();
    if (ref.mounted) {
      state = status;
    }
    return status;
  }

  /// Persists a newly published confession timestamp inside the 24h window.
  Future<ConfessionQuotaStatus> recordSubmission() async {
    final status =
        await ref.read(confessionQuotaTrackerProvider).recordSubmission();
    if (ref.mounted) {
      state = status;
    }
    return status;
  }

  /// Marks quota exhausted when the backend returns HTTP 429 (`RATE_LIMITED`).
  Future<ConfessionQuotaStatus> markLimitReachedFromServer({
    Duration? retryAfter,
  }) async {
    final status = await ref
        .read(confessionQuotaTrackerProvider)
        .markLimitReachedFromServer(retryAfter: retryAfter);
    if (ref.mounted) {
      state = status;
    }
    return status;
  }
}

/// Global provider for the rolling 24-hour confession quota state.
final confessionQuotaProvider =
    NotifierProvider<ConfessionQuotaNotifier, ConfessionQuotaStatus>(
  ConfessionQuotaNotifier.new,
);

/// Global provider for Guess Who Confessions state.
final confessionsProvider =
    NotifierProvider<ConfessionsNotifier, ConfessionsState>(
  ConfessionsNotifier.new,
);
