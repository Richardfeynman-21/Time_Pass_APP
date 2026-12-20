import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/session/session_provider.dart';
import '../../../messages/domain/models/messages_models.dart';
import '../../../messages/presentation/providers/messages_provider.dart';
import '../../domain/models/connect_models.dart';

/// Manages Campus Connect deck filtering, swipes, incoming requests, and deck resets via `/connect/*`.
class ConnectNotifier extends Notifier<ConnectState> {
  static const Duration _requestsFreshnessWindow = Duration(seconds: 30);

  bool _hasAttemptedLoad = false;
  int _deckLoadSeq = 0;
  ConnectAudienceFilter? _inFlightDeckFilter;
  Future<void>? _loadRequestsFuture;
  DateTime? _lastRequestsFetchedAt;
  final Set<String> _inFlightRequestIds = <String>{};
  final Set<String> _inFlightProfileIds = <String>{};
  bool _isResettingDeck = false;

  @override
  ConnectState build() {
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
    return const ConnectState();
  }

  Future<void> ensureLoaded() async {
    if (_hasAttemptedLoad) return;
    _hasAttemptedLoad = true;
    await loadDeck();
  }

  /// Fetches `GET /connect/deck`, `GET /connect/pulse`, and `GET /connect/requests`.
  Future<void> loadDeck() async {
    if (ref.read(sessionProvider).isGenderMissing) {
      state = state.copyWith(
        profiles: const <ConnectProfile>[],
        requests: const <ConnectRequestItem>[],
        isLoading: false,
        errorMessage:
            'Account gender is required to access the Campus Connect deck.',
      );
      return;
    }
    final targetFilter = state.selectedFilter;
    if (state.isLoading && _inFlightDeckFilter == targetFilter) return;

    _hasAttemptedLoad = true;
    _inFlightDeckFilter = targetFilter;
    final seq = ++_deckLoadSeq;
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    final api = ref.read(apiClientProvider);

    try {
      final results =
          await Future.wait<Map<String, dynamic>>(<Future<Map<String, dynamic>>>[
        api.getJson(
          '/connect/deck',
          queryParameters: <String, dynamic>{
            'filter': targetFilter.name,
            'limit': 20,
          },
        ),
        api.getJson('/connect/pulse').catchError(
              (_) => const <String, dynamic>{
                'matches_tonight': 0,
                'active_users_now': 0,
              },
            ),
        api.getJson('/connect/requests').catchError(
              (_) => const <String, dynamic>{'requests': <dynamic>[]},
            ),
      ]);
      if (!ref.mounted || seq != _deckLoadSeq) return;

      final deckJson = results[0];
      final pulseJson = results[1];
      final requestsJson = results[2];

      final rawProfiles =
          deckJson['profiles'] as List<dynamic>? ?? const <dynamic>[];
      final profiles = rawProfiles
          .whereType<Map<String, dynamic>>()
          .map(ConnectProfile.fromJson)
          .toList(growable: false);
      final rawRequests =
          requestsJson['requests'] as List<dynamic>? ?? const <dynamic>[];
      final requests = rawRequests
          .whereType<Map<String, dynamic>>()
          .map(ConnectRequestItem.fromJson)
          .where((r) => r.id.isNotEmpty)
          .toList(growable: false);

      _lastRequestsFetchedAt = DateTime.now();
      state = state.copyWith(
        profiles: profiles,
        requests: requests,
        passedIds: const <String>{},
        likedIds: const <String>{},
        matchesTonight: (pulseJson['matches_tonight'] as num?)?.toInt() ?? 0,
        activeUsersNow: ((pulseJson['active_users_now'] ??
                    pulseJson['online_users_now'] ??
                    pulseJson['active_count'] ??
                    pulseJson['active_users']) as num?)
                ?.toInt() ??
            0,
        isLoading: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted || seq != _deckLoadSeq) return;
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      if (!ref.mounted || seq != _deckLoadSeq) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load Campus Connect deck.',
      );
    } finally {
      if (seq == _deckLoadSeq) {
        _inFlightDeckFilter = null;
      }
    }
  }

  /// Ensures requests are loaded on screen entry without duplicating a fetch
  /// that [loadDeck] or a recent [loadRequests] just completed.
  Future<void> ensureRequestsLoaded() {
    final lastFetched = _lastRequestsFetchedAt;
    if (lastFetched != null &&
        DateTime.now().difference(lastFetched) < _requestsFreshnessWindow) {
      return Future<void>.value();
    }
    return loadRequests();
  }

  /// Fetches incoming like requests via `GET /connect/requests`.
  Future<void> loadRequests() {
    final inFlight = _loadRequestsFuture;
    if (inFlight != null) return inFlight;

    final future = _performLoadRequests();
    _loadRequestsFuture = future;
    future.whenComplete(() {
      if (identical(_loadRequestsFuture, future)) {
        _loadRequestsFuture = null;
      }
    });
    return future;
  }

  Future<void> _performLoadRequests() async {
    if (ref.read(sessionProvider).isGenderMissing) {
      state = state.copyWith(
        requests: const <ConnectRequestItem>[],
        isRequestsLoading: false,
        errorMessage:
            'Account gender is required to access Connect requests.',
      );
      return;
    }
    state = state.copyWith(isRequestsLoading: true, clearErrorMessage: true);
    try {
      final json = await ref.read(apiClientProvider).getJson('/connect/requests');
      if (!ref.mounted) return;
      final rawRequests =
          json['requests'] as List<dynamic>? ?? const <dynamic>[];
      final requests = rawRequests
          .whereType<Map<String, dynamic>>()
          .map(ConnectRequestItem.fromJson)
          .where((r) => r.id.isNotEmpty)
          .toList(growable: false);
      _lastRequestsFetchedAt = DateTime.now();
      state = state.copyWith(
        requests: requests,
        isRequestsLoading: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isRequestsLoading: false,
        errorMessage: error.message,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isRequestsLoading: false,
        errorMessage: 'Could not load Connect requests.',
      );
    }
  }

  ConnectRequestItem? _findRequest(String requestId) {
    for (final request in state.requests) {
      if (request.id == requestId) return request;
    }
    return null;
  }

  /// Accepts an incoming request via `POST /connect/requests/{requestId}/accept`.
  Future<ConnectLikeResult> acceptRequest(String requestId) async {
    if (!_inFlightRequestIds.add(requestId)) {
      return const ConnectLikeResult(profile: null, isMutualMatch: false);
    }
    final target = _findRequest(requestId);
    if (target == null) {
      _inFlightRequestIds.remove(requestId);
      return const ConnectLikeResult(profile: null, isMutualMatch: false);
    }

    final prevRequests = state.requests;
    state = state.copyWith(
      requests: prevRequests
          .where((r) => r.id != requestId)
          .toList(growable: false),
      clearLastMatchedHandle: true,
    );

    try {
      final response = await ref
          .read(apiClientProvider)
          .postJson('/connect/requests/$requestId/accept');
      if (!ref.mounted) {
        return ConnectLikeResult(profile: target.profile, isMutualMatch: true);
      }

      final isMatch = response['is_mutual_match'] as bool? ?? true;
      final convJson = response['conversation'] as Map<String, dynamic>?;
      final conversation =
          convJson != null ? ChatConversation.fromJson(convJson) : null;

      if (isMatch) {
        state = state.copyWith(
          lastMatchedHandle: target.profile.handle,
          matchesTonight: state.matchesTonight + 1,
        );
        if (conversation != null) {
          ref
              .read(messagesProvider.notifier)
              .upsertMatchConversation(conversation);
        }
      }

      return ConnectLikeResult(
        profile: target.profile,
        isMutualMatch: isMatch,
        conversation: conversation,
      );
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(requests: prevRequests);
      }
      return const ConnectLikeResult(profile: null, isMutualMatch: false);
    } finally {
      _inFlightRequestIds.remove(requestId);
    }
  }

  /// Declines an incoming request via `POST /connect/requests/{requestId}/decline`.
  Future<ConnectProfile?> declineRequest(String requestId) async {
    if (!_inFlightRequestIds.add(requestId)) return null;
    final target = _findRequest(requestId);
    if (target == null) {
      _inFlightRequestIds.remove(requestId);
      return null;
    }

    final prevRequests = state.requests;
    state = state.copyWith(
      requests: prevRequests
          .where((r) => r.id != requestId)
          .toList(growable: false),
    );

    try {
      await ref
          .read(apiClientProvider)
          .postJson('/connect/requests/$requestId/decline');
      return target.profile;
    } catch (_) {
      if (ref.mounted) {
        state = state.copyWith(requests: prevRequests);
      }
      return null;
    } finally {
      _inFlightRequestIds.remove(requestId);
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
    if (active == null || !_inFlightProfileIds.add(active.id)) return null;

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
      if (ref.mounted) {
        state = state.copyWith(passedIds: prevPassed);
      }
      return null;
    } finally {
      _inFlightProfileIds.remove(active.id);
    }
  }

  /// Records Like via `POST /connect/profiles/{profileId}/like`.
  /// Mutual matches are strictly determined by the server response (`is_mutual_match`).
  Future<ConnectLikeResult> likeActiveProfile() async {
    final active = state.activeProfile;
    if (active == null || !_inFlightProfileIds.add(active.id)) {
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
      if (!ref.mounted) {
        return const ConnectLikeResult(profile: null, isMutualMatch: false);
      }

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
      if (ref.mounted) {
        state = state.copyWith(likedIds: prevLiked);
      }
      return const ConnectLikeResult(profile: null, isMutualMatch: false);
    } finally {
      _inFlightProfileIds.remove(active.id);
    }
  }

  /// Permanently hides the active profile via `POST /connect/profiles/{profileId}/hide`.
  Future<ConnectProfile?> hideActiveProfile() async {
    final active = state.activeProfile;
    if (active == null || !_inFlightProfileIds.add(active.id)) return null;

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
      if (ref.mounted) {
        state = state.copyWith(hiddenIds: prevHidden);
      }
      return null;
    } finally {
      _inFlightProfileIds.remove(active.id);
    }
  }

  /// Reports the active profile via `POST /connect/profiles/{profileId}/report`.
  Future<ConnectProfile?> reportActiveProfile({
    String reason = 'inappropriate',
  }) async {
    final active = state.activeProfile;
    if (active == null || !_inFlightProfileIds.add(active.id)) return null;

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
      if (ref.mounted) {
        state = state.copyWith(reportedIds: prevReported);
      }
      return null;
    } finally {
      _inFlightProfileIds.remove(active.id);
    }
  }

  /// Re-queues previously passed profiles via `POST /connect/deck/reset`.
  Future<void> resetDeck() async {
    if (_isResettingDeck || state.isLoading) return;
    _isResettingDeck = true;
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
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not reset deck.',
      );
    } finally {
      _isResettingDeck = false;
    }
  }
}

/// Riverpod provider exposing [ConnectState] and [ConnectNotifier].
final connectProvider = NotifierProvider<ConnectNotifier, ConnectState>(
  ConnectNotifier.new,
);
