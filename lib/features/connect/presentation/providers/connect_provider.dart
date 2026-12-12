import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../messages/domain/models/messages_models.dart';
import '../../../messages/presentation/providers/messages_provider.dart';
import '../../domain/models/connect_models.dart';

/// Manages Campus Connect deck filtering, swipes, waves, and deck resets via `/connect/*`.
class ConnectNotifier extends Notifier<ConnectState> {
  bool _hasAttemptedLoad = false;

  @override
  ConnectState build() => const ConnectState();

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    await loadDeck();
  }

  /// Fetches `GET /connect/deck` and `GET /connect/pulse`.
  Future<void> loadDeck() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    final api = ref.read(apiClientProvider);

    try {
      final results =
          await Future.wait<Map<String, dynamic>>(<Future<Map<String, dynamic>>>[
        api.getJson(
          '/connect/deck',
          queryParameters: <String, dynamic>{
            'filter': state.selectedFilter.name,
            'limit': 20,
          },
        ),
        api.getJson('/connect/pulse'),
      ]);
      if (!ref.mounted) return;

      final deckJson = results[0];
      final pulseJson = results[1];

      final rawProfiles =
          deckJson['profiles'] as List<dynamic>? ?? const <dynamic>[];
      final profiles = rawProfiles
          .whereType<Map<String, dynamic>>()
          .map(ConnectProfile.fromJson)
          .toList(growable: false);
      final wavedIds =
          (deckJson['waved_ids'] as List<dynamic>? ?? const <dynamic>[])
              .map((e) => e.toString())
              .toSet();

      state = state.copyWith(
        profiles: profiles,
        wavedIds: wavedIds,
        passedIds: const <String>{},
        likedIds: const <String>{},
        matchesTonight: (pulseJson['matches_tonight'] as num?)?.toInt() ?? 0,
        activeUsersNow: (pulseJson['active_users_now'] as num?)?.toInt() ?? 0,
        isLoading: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load Campus Connect deck.',
      );
    }
  }

  /// Updates the active audience filter and refreshes the deck from server.
  void setFilter(ConnectAudienceFilter filter) {
    if (state.selectedFilter == filter) return;
    _hasAttemptedLoad = true;
    state = state.copyWith(
      selectedFilter: filter,
      clearLastMatchedHandle: true,
    );
    unawaited(loadDeck());
  }

  /// Records Pass via `POST /connect/profiles/{profileId}/pass`.
  Future<ConnectProfile?> passActiveProfile() async {
    final active = state.activeProfile;
    if (active == null) return null;

    final prevPassed = state.passedIds;
    state = state.copyWith(
      passedIds: <String>{...prevPassed, active.id},
      clearLastMatchedHandle: true,
    );

    try {
      await ref
          .read(apiClientProvider)
          .postJson('/connect/profiles/${active.id}/pass');
      return active;
    } catch (_) {
      state = state.copyWith(passedIds: prevPassed);
      return null;
    }
  }

  /// Sends a Wave via `POST /connect/profiles/{profileId}/wave`.
  Future<ConnectProfile?> waveActiveProfile() async {
    final active = state.activeProfile;
    if (active == null) return null;

    final prevWaved = state.wavedIds;
    state = state.copyWith(
      wavedIds: <String>{...prevWaved, active.id},
      clearLastMatchedHandle: true,
    );

    try {
      await ref
          .read(apiClientProvider)
          .postJson('/connect/profiles/${active.id}/wave');
      return active;
    } catch (_) {
      state = state.copyWith(wavedIds: prevWaved);
      return null;
    }
  }

  /// Records Like via `POST /connect/profiles/{profileId}/like`.
  /// Mutual matches are strictly determined by the server response (`is_mutual_match`).
  Future<ConnectLikeResult> likeActiveProfile() async {
    final active = state.activeProfile;
    if (active == null) {
      return const ConnectLikeResult(profile: null, isMutualMatch: false);
    }

    final prevLiked = state.likedIds;
    state = state.copyWith(
      likedIds: <String>{...prevLiked, active.id},
      clearLastMatchedHandle: true,
    );

    try {
      final response = await ref
          .read(apiClientProvider)
          .postJson('/connect/profiles/${active.id}/like');

      final isMatch = response['is_mutual_match'] as bool? ?? false;
      final convJson = response['conversation'] as Map<String, dynamic>?;
      final conversation =
          convJson != null ? ChatConversation.fromJson(convJson) : null;

      if (isMatch) {
        state = state.copyWith(lastMatchedHandle: active.handle);
        if (conversation != null) {
          ref
              .read(messagesProvider.notifier)
              .upsertMatchConversation(conversation);
        }
      }

      return ConnectLikeResult(
        profile: active,
        isMutualMatch: isMatch,
        conversation: conversation,
      );
    } catch (_) {
      state = state.copyWith(likedIds: prevLiked);
      return const ConnectLikeResult(profile: null, isMutualMatch: false);
    }
  }

  /// Permanently hides the active profile via `POST /connect/profiles/{profileId}/hide`.
  Future<ConnectProfile?> hideActiveProfile() async {
    final active = state.activeProfile;
    if (active == null) return null;

    final prevHidden = state.hiddenIds;
    state = state.copyWith(
      hiddenIds: <String>{...prevHidden, active.id},
      clearLastMatchedHandle: true,
    );

    try {
      await ref
          .read(apiClientProvider)
          .postJson('/connect/profiles/${active.id}/hide');
      return active;
    } catch (_) {
      state = state.copyWith(hiddenIds: prevHidden);
      return null;
    }
  }

  /// Reports the active profile via `POST /connect/profiles/{profileId}/report`.
  Future<ConnectProfile?> reportActiveProfile({
    String reason = 'inappropriate',
  }) async {
    final active = state.activeProfile;
    if (active == null) return null;

    final prevReported = state.reportedIds;
    state = state.copyWith(
      reportedIds: <String>{...prevReported, active.id},
      clearLastMatchedHandle: true,
    );

    try {
      await ref.read(apiClientProvider).postJson(
        '/connect/profiles/${active.id}/report',
        data: <String, dynamic>{'reason': reason},
      );
      return active;
    } catch (_) {
      state = state.copyWith(reportedIds: prevReported);
      return null;
    }
  }

  /// Re-queues previously passed profiles via `POST /connect/deck/reset`.
  Future<void> resetDeck() async {
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final json = await ref.read(apiClientProvider).postJson('/connect/deck/reset');
      if (!ref.mounted) return;
      final rawProfiles =
          json['profiles'] as List<dynamic>? ?? const <dynamic>[];
      final profiles = rawProfiles
          .whereType<Map<String, dynamic>>()
          .map(ConnectProfile.fromJson)
          .toList(growable: false);
      state = state.copyWith(
        profiles: profiles,
        passedIds: const <String>{},
        hiddenIds: const <String>{},
        isLoading: false,
        clearLastMatchedHandle: true,
      );
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not reset deck.',
      );
    }
  }
}

/// Riverpod provider exposing [ConnectState] and [ConnectNotifier].
final connectProvider = NotifierProvider<ConnectNotifier, ConnectState>(
  ConnectNotifier.new,
);
