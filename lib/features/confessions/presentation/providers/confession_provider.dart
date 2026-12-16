import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/network/paginated_result.dart';
import '../../../feed/domain/models/feed_models.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../domain/models/confession_models.dart';
import '../../domain/validators/confession_validator.dart';

/// Riverpod 3 [Notifier] managing Guess Who confessions, inline drawers, and publishing.
class ConfessionsNotifier extends Notifier<ConfessionsState> {
  bool _hasAttemptedLoad = false;
  final Set<String> _loadingDetailIds = <String>{};
  final Set<String> _submittingGuessIds = <String>{};
  bool _isPublishing = false;

  @override
  ConfessionsState build() {
    return const ConfessionsState(confessions: <ConfessionItem>[]);
  }

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    await loadConfessions(refresh: true);
  }

  /// Fetches `GET /confessions?cursor=...&limit=20`.
  Future<void> loadConfessions({bool refresh = true}) async {
    if (refresh) {
      if (state.isLoading) return;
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
  Future<String?> loadConfessionDetail(String confessionId) async {
    if (!_loadingDetailIds.add(confessionId)) return null;
    try {
      final api = ref.read(apiClientProvider);
      final detailJson = await api.getJson('/confessions/$confessionId');
      final guessesJson = await api.getJson(
        '/confessions/$confessionId/guesses',
        queryParameters: const <String, dynamic>{'limit': 30},
      );
      if (!ref.mounted) return null;

      final item = ConfessionItem.fromJson(detailJson);
      final guessesPage = PaginatedResult<ConfessionGuess>.fromJson(
        guessesJson,
        ConfessionGuess.fromJson,
      );
      final guessCount = (guessesJson['guess_count'] as num?)?.toInt() ??
          item.guessCount;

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
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not load confession details.';
    } finally {
      _loadingDetailIds.remove(confessionId);
    }
  }

  List<String>? customCluesFor(String confessionId) {
    for (final item in state.confessions) {
      if (item.id == confessionId) {
        return item.customClues;
      }
    }
    return null;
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

      final updated = state.confessions.map((item) {
        if (item.id != confessionId) return item;
        return item.copyWith(
          guessCount: nextCount ?? (item.guessCount + 1),
          guesses: <ConfessionGuess>[newGuess, ...item.guesses],
        );
      }).toList(growable: false);

      state = state.copyWith(confessions: updated);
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
    required String body,
    String firstLetter = '',
    String branch = '',
    List<String>? customClues,
    bool postWithoutClues = false,
  }) async {
    if (_isPublishing) return null;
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
        clearExpandedGuessCardId: true,
      );

      final feedPostJson = response['feed_post'] as Map<String, dynamic>?;
      if (feedPostJson != null) {
        ref
            .read(feedProvider.notifier)
            .prependExternalPost(FeedPost.fromJson(feedPostJson));
      }
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not publish confession. Please try again.';
    } finally {
      _isPublishing = false;
    }
  }
}

/// Global provider for Guess Who Confessions state.
final confessionsProvider =
    NotifierProvider<ConfessionsNotifier, ConfessionsState>(
  ConfessionsNotifier.new,
);
