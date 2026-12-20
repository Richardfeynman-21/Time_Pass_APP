import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/cache/local_cache_store.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/session/session_provider.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../domain/models/my_activity_models.dart';
import 'profile_provider.dart';

/// Notifier managing user posts & confessions shown on [MyActivityScreen].
class MyActivityNotifier extends Notifier<MyActivityState> {
  static const Duration _freshnessWindow = Duration(seconds: 45);
  DateTime? _lastFetchedAt;

  @override
  MyActivityState build() {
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
    return const MyActivityState();
  }

  /// Selects which tab filter is active (`All`, `Posts`, `Confessions`).
  void setFilter(ActivityFilter filter) {
    if (state.activeFilter == filter) return;
    state = state.copyWith(activeFilter: filter);
  }

  /// Invalidates in-memory & disk activity cache (e.g. after publishing a post/confession).
  void invalidateCache() {
    _lastFetchedAt = null;
    unawaited(ref.read(localCacheStoreProvider).remove('my_activity_v1'));
  }

  /// Loads `GET /users/me/activity` and optionally sets [initialFilter].
  Future<void> loadActivity({
    ActivityFilter? initialFilter,
    bool force = false,
  }) async {
    if (initialFilter != null && state.activeFilter != initialFilter) {
      state = state.copyWith(activeFilter: initialFilter);
    }
    if (state.isLoading) return;
    final isFresh = _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) < _freshnessWindow;
    if (!force && isFresh) return;

    final cache = ref.read(localCacheStoreProvider);
    if (state.items.isEmpty) {
      final cached = cache.readJson<Map<String, dynamic>>(
        'my_activity_v1',
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if (cached != null) {
        final rawItems =
            cached.value['items'] as List<dynamic>? ?? const <dynamic>[];
        final items = rawItems
            .whereType<Map<String, dynamic>>()
            .map(MyActivityItem.fromJson)
            .toList(growable: false);
        if (items.isNotEmpty) {
          state = state.copyWith(items: items, clearErrorMessage: true);
        }
      }
    }

    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final json =
          await ref.read(apiClientProvider).getJson('/users/me/activity');
      _lastFetchedAt = DateTime.now();
      unawaited(cache.writeJson('my_activity_v1', json));
      final rawItems = json['items'] as List<dynamic>? ?? const <dynamic>[];
      final items = rawItems
          .whereType<Map<String, dynamic>>()
          .map(MyActivityItem.fromJson)
          .toList(growable: false);
      state = state.copyWith(
        items: items,
        isLoading: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: error.message,
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load your activity.',
      );
    }
  }

  /// Deletes a user post optimistically via `DELETE /posts/{postId}`.
  Future<String?> deletePost(MyActivityItem item) async {
    if (!item.isPost) return null;
    if (state.deletingIds.contains(item.id)) return null;

    final previousItems = state.items;
    final deletingTargetId = item.targetThreadId ?? item.id;
    state = state.copyWith(
      items: previousItems.where((i) => i.id != item.id).toList(growable: false),
      deletingIds: <String>{...state.deletingIds, item.id},
    );

    try {
      await ref.read(apiClientProvider).deleteJson('/posts/$deletingTargetId');
      unawaited(ref.read(localCacheStoreProvider).remove('my_activity_v1'));
      ref.read(feedProvider.notifier).removePostLocally(deletingTargetId);
      await ref.read(profileProvider.notifier).refreshProfile();
      final nextDeleting = Set<String>.from(state.deletingIds)..remove(item.id);
      state = state.copyWith(deletingIds: nextDeleting);
      return null;
    } on ApiException catch (error) {
      final nextDeleting = Set<String>.from(state.deletingIds)..remove(item.id);
      state = state.copyWith(
        items: previousItems,
        deletingIds: nextDeleting,
      );
      return error.message;
    } catch (_) {
      final nextDeleting = Set<String>.from(state.deletingIds)..remove(item.id);
      state = state.copyWith(
        items: previousItems,
        deletingIds: nextDeleting,
      );
      return 'Could not delete post.';
    }
  }
}

final myActivityProvider =
    NotifierProvider<MyActivityNotifier, MyActivityState>(
  MyActivityNotifier.new,
);
