import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../feed/presentation/providers/feed_provider.dart';
import '../../domain/models/my_activity_models.dart';
import 'profile_provider.dart';

/// Notifier managing user posts & confessions shown on [MyActivityScreen].
class MyActivityNotifier extends Notifier<MyActivityState> {
  @override
  MyActivityState build() => const MyActivityState();

  /// Selects which tab filter is active (`All`, `Posts`, `Confessions`).
  void setFilter(ActivityFilter filter) {
    if (state.activeFilter == filter) return;
    state = state.copyWith(activeFilter: filter);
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
    if (!force && state.items.isNotEmpty) return;

    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final json =
          await ref.read(apiClientProvider).getJson('/users/me/activity');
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
