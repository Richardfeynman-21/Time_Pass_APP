import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show PaintingBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/domain/models/auth_models.dart';
import '../../features/profile/domain/models/profile_models.dart';
import '../cache/disk_image_cache.dart';
import '../cache/local_cache_store.dart';
import '../media/media_upload_service.dart';
import '../network/api_client.dart';
import '../network/api_exception.dart';
import '../network/realtime_service.dart';
import '../notifications/push_notification_service.dart';
import '../storage/token_storage.dart';

/// SharedPreferences provider overridden in `main.dart` at startup (nullable in tests).
final sharedPreferencesProvider = Provider<SharedPreferences?>((ref) => null);

/// Global authentication lifecycle status.
enum SessionStatus {
  unknown,
  unauthenticated,
  onboarding,
  authenticated,
}

/// Unified authenticated user session state shared across router, shell, feed,
/// threads, confessions, campus hub, and profile.
@immutable
class SessionState {
  const SessionState({
    this.status = SessionStatus.unknown,
    this.user = const UserProfileState.empty(),
    this.verifiedProfile,
    this.unreadConnectCount = 0,
    this.activeChatId,
    this.isBootstrapping = false,
  });

  factory SessionState.fromSeedJson({
    required SessionStatus status,
    Map<String, dynamic>? userJson,
    Map<String, dynamic>? verifiedProfileJson,
    int unreadConnectCount = 0,
  }) {
    return SessionState(
      status: status,
      user: userJson != null
          ? UserProfileState.fromJson(userJson)
          : const UserProfileState.empty(),
      verifiedProfile: verifiedProfileJson != null
          ? VerifiedCampusProfile.fromJson(verifiedProfileJson)
          : null,
      unreadConnectCount: unreadConnectCount,
    );
  }

  final SessionStatus status;
  final UserProfileState user;
  final VerifiedCampusProfile? verifiedProfile;
  final int unreadConnectCount;
  final String? activeChatId;
  final bool isBootstrapping;

  bool get isAuthenticated => status == SessionStatus.authenticated;

  static const Set<String> _unspecifiedGenderValues = <String>{
    '',
    'not shared by google',
    'not verified yet',
    'unspecified',
    'not specified',
    'none',
    'unknown',
    'n/a',
  };

  static bool _isSpecifiedGender(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    return !_unspecifiedGenderValues.contains(normalized);
  }

  /// True when the account has a valid gender from profile or verified OAuth data.
  bool get hasSpecifiedGender =>
      _isSpecifiedGender(user.gender) ||
      _isSpecifiedGender(verifiedProfile?.genderRawValue) ||
      _isSpecifiedGender(verifiedProfile?.genderLabel);

  /// True once account/session data has been loaded (not an unbootstrapped stub).
  bool get isAccountLoaded =>
      status == SessionStatus.authenticated ||
      status == SessionStatus.onboarding ||
      user.handle.isNotEmpty ||
      verifiedProfile != null;

  /// True when the loaded account has no gender specified and must stay view-only.
  bool get isGenderMissing => isAccountLoaded && !hasSpecifiedGender;

  String get handle => user.handle;

  String get formattedHandle =>
      user.handle.isEmpty ? '' : user.formattedHandle;

  String get avatarInitials {
    final cleaned = user.handle.replaceAll('@', '').trim();
    if (cleaned.isEmpty) return '?';
    final parts = cleaned.split('_').where((p) => p.isNotEmpty).toList();
    if (parts.length >= 2) {
      final first = String.fromCharCodes(parts[0].runes.take(1));
      final second = String.fromCharCodes(parts[1].runes.take(1));
      return '$first$second'.toUpperCase();
    }
    return String.fromCharCodes(cleaned.runes.take(2)).toUpperCase();
  }

  SessionState copyWith({
    SessionStatus? status,
    UserProfileState? user,
    VerifiedCampusProfile? verifiedProfile,
    bool clearVerifiedProfile = false,
    int? unreadConnectCount,
    String? activeChatId,
    bool clearActiveChatId = false,
    bool? isBootstrapping,
  }) {
    return SessionState(
      status: status ?? this.status,
      user: user ?? this.user,
      verifiedProfile: clearVerifiedProfile
          ? null
          : (verifiedProfile ?? this.verifiedProfile),
      unreadConnectCount: unreadConnectCount ?? this.unreadConnectCount,
      activeChatId:
          clearActiveChatId ? null : (activeChatId ?? this.activeChatId),
      isBootstrapping: isBootstrapping ?? this.isBootstrapping,
    );
  }
}

/// Manages session bootstrap, token lifecycle, WebSocket connection, and FCM registration.
class SessionNotifier extends Notifier<SessionState> {
  static const String _cachedUserKey = 'trashly_cached_user_v1';
  static const String _cachedSessionKey = 'trashly_cached_session_v2';
  Future<void>? _bootstrapFuture;
  Future<void>? _logoutFuture;
  Future<void>? _clearSessionFuture;
  Future<void>? _reconcileFuture;

  @override
  SessionState build() {
    ref.read(apiClientProvider).onSessionExpired = () {
      unawaited(clearSessionLocally());
    };
    return const SessionState();
  }

  /// Restores persisted tokens from secure storage and calls `GET /auth/me`.
  Future<void> bootstrap() {
    final active = _bootstrapFuture;
    if (active != null) return active;
    final future = _runBootstrap().whenComplete(() {
      _bootstrapFuture = null;
    });
    _bootstrapFuture = future;
    return future;
  }

  Future<void> _runBootstrap() async {
    state = state.copyWith(isBootstrapping: true);
    final tokenStorage = ref.read(tokenStorageProvider);
    final tokens = await tokenStorage.readTokens();

    if (tokens == null || tokens.accessToken.isEmpty) {
      ref.read(localCacheStoreProvider).setUserScope(null);
      state = const SessionState(
        status: SessionStatus.unauthenticated,
        isBootstrapping: false,
      );
      return;
    }

    // Fast path: if we have a cached onboarded session, hydrate immediately so
    // the app renders cached feed/profile right away while /auth/me reconciles
    // in the background.
    if (_restoreCachedSessionIfAvailable()) {
      unawaited(ref.read(realtimeServiceProvider).connect(tokens.accessToken));
      unawaited(
        ref.read(pushNotificationServiceProvider).requestPermissionAndRegisterToken(),
      );
      unawaited(_reconcileSessionInBackground());
      return;
    }

    await _fetchAndApplyAuthMe(tokens.accessToken);
  }

  Future<void> _reconcileSessionInBackground() {
    final active = _reconcileFuture;
    if (active != null) return active;
    final future = _fetchAndApplyAuthMe(null).whenComplete(() {
      _reconcileFuture = null;
    });
    _reconcileFuture = future;
    return future;
  }

  Future<void> _fetchAndApplyAuthMe(String? accessToken) async {
    try {
      final mePayload = await ref.read(apiClientProvider).getJson('/auth/me');
      if (!ref.mounted) return;
      _applyAuthMePayload(mePayload);
      if (accessToken != null) {
        unawaited(ref.read(realtimeServiceProvider).connect(accessToken));
        if (state.status == SessionStatus.authenticated) {
          unawaited(
            ref.read(pushNotificationServiceProvider).requestPermissionAndRegisterToken(),
          );
        }
      }
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      if (error.isUnauthorized) {
        await clearSessionLocally();
      } else if (state.status != SessionStatus.authenticated) {
        _restoreCachedFallback();
      }
    } catch (_) {
      if (!ref.mounted) return;
      if (state.status != SessionStatus.authenticated) {
        _restoreCachedFallback();
      }
    }
  }

  void _applyAuthMePayload(Map<String, dynamic> payload) {
    final userJson = payload['user'] as Map<String, dynamic>?;
    final verifiedJson = payload['verified_profile'] as Map<String, dynamic>?;
    final unreadCount =
        (payload['unread_connect_count'] as num?)?.toInt() ?? 0;

    final user = userJson != null
        ? UserProfileState.fromJson(userJson)
        : const UserProfileState.empty();
    final verified = verifiedJson != null
        ? VerifiedCampusProfile.fromJson(verifiedJson)
        : state.verifiedProfile;

    final onboarded =
        (userJson?['onboarded'] as bool?) ?? user.handle.isNotEmpty;
    final nextStatus =
        onboarded ? SessionStatus.authenticated : SessionStatus.onboarding;

    state = state.copyWith(
      status: nextStatus,
      user: user,
      verifiedProfile: verified,
      unreadConnectCount: unreadCount < 0 ? 0 : unreadCount,
      isBootstrapping: false,
    );

    if (onboarded) {
      _syncCacheScope(user);
      unawaited(
        _cacheSessionSnapshot(
          user: user,
          verifiedProfile: verified,
          unreadConnectCount: unreadCount < 0 ? 0 : unreadCount,
        ),
      );
    }
  }

  void _syncCacheScope(UserProfileState user) {
    final scope = user.lockedEmail.trim().isNotEmpty
        ? user.lockedEmail.trim()
        : user.handle.trim();
    ref.read(localCacheStoreProvider).setUserScope(scope);
  }

  bool _restoreCachedSessionIfAvailable() {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return false;

    final rawSession = prefs.getString(_cachedSessionKey);
    if (rawSession != null && rawSession.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSession) as Map<String, dynamic>;
        final userJson = decoded['user'] as Map<String, dynamic>?;
        final verifiedJson = decoded['verified_profile'] as Map<String, dynamic>?;
        final unread = (decoded['unread_connect_count'] as num?)?.toInt() ?? 0;
        if (userJson != null) {
          final cachedUser = UserProfileState.fromJson(userJson);
          if (cachedUser.handle.isNotEmpty) {
            _syncCacheScope(cachedUser);
            state = state.copyWith(
              status: SessionStatus.authenticated,
              user: cachedUser,
              verifiedProfile: verifiedJson != null
                  ? VerifiedCampusProfile.fromJson(verifiedJson)
                  : null,
              unreadConnectCount: unread < 0 ? 0 : unread,
              isBootstrapping: false,
            );
            return true;
          }
        }
      } catch (_) {}
    }

    final rawUser = prefs.getString(_cachedUserKey);
    if (rawUser != null && rawUser.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawUser) as Map<String, dynamic>;
        final cachedUser = UserProfileState.fromJson(decoded);
        if (cachedUser.handle.isNotEmpty) {
          _syncCacheScope(cachedUser);
          state = state.copyWith(
            status: SessionStatus.authenticated,
            user: cachedUser,
            isBootstrapping: false,
          );
          return true;
        }
      } catch (_) {}
    }
    return false;
  }

  void _restoreCachedFallback() {
    if (_restoreCachedSessionIfAvailable()) {
      unawaited(ref.read(realtimeServiceProvider).connect());
      return;
    }
    state = state.copyWith(
      status: SessionStatus.authenticated,
      isBootstrapping: false,
    );
  }

  Future<void> _cacheSessionSnapshot({
    required UserProfileState user,
    VerifiedCampusProfile? verifiedProfile,
    int? unreadConnectCount,
  }) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return;
    final userJson = user.toJson();
    await prefs.setString(_cachedUserKey, jsonEncode(userJson));
    await prefs.setString(
      _cachedSessionKey,
      jsonEncode(<String, dynamic>{
        'user': userJson,
        if (verifiedProfile != null)
          'verified_profile': verifiedProfile.toJson(),
        'unread_connect_count': unreadConnectCount ?? state.unreadConnectCount,
      }),
    );
  }

  /// Called after OAuth completes with verified profile + optional tokens.
  Future<void> onOAuthAuthenticated({
    required VerifiedCampusProfile verifiedProfile,
    AuthTokens? tokens,
    bool onboarded = false,
    UserProfileState? user,
  }) async {
    if (tokens != null && tokens.accessToken.isNotEmpty) {
      await ref.read(tokenStorageProvider).saveTokens(tokens);
    }

    final resolvedUser = user ??
        const UserProfileState.empty().copyWith(
          lockedEmail: verifiedProfile.email ?? '',
          gender: verifiedProfile.genderRawValue ??
              (verifiedProfile.genderLabel == 'Not shared by Google'
                  ? ''
                  : verifiedProfile.genderLabel),
        );

    final isOnboarded = onboarded && resolvedUser.handle.isNotEmpty;
    state = state.copyWith(
      status:
          isOnboarded ? SessionStatus.authenticated : SessionStatus.onboarding,
      user: resolvedUser,
      verifiedProfile: verifiedProfile,
      isBootstrapping: false,
    );

    if (isOnboarded) {
      _syncCacheScope(resolvedUser);
      unawaited(
        _cacheSessionSnapshot(
          user: resolvedUser,
          verifiedProfile: verifiedProfile,
        ),
      );
      unawaited(ref.read(realtimeServiceProvider).connect(tokens?.accessToken));
      unawaited(
        ref.read(pushNotificationServiceProvider).requestPermissionAndRegisterToken(),
      );
    }
  }

  /// Called after `POST /users/onboarding` succeeds.
  Future<void> completeOnboarding(UserProfileState user) async {
    state = state.copyWith(
      status: SessionStatus.authenticated,
      user: user,
      isBootstrapping: false,
    );
    _syncCacheScope(user);
    await _cacheSessionSnapshot(
      user: user,
      verifiedProfile: state.verifiedProfile,
    );
    unawaited(ref.read(realtimeServiceProvider).connect());
    unawaited(
      ref.read(pushNotificationServiceProvider).requestPermissionAndRegisterToken(),
    );
  }

  /// Updates the cached [UserProfileState] across the app after profile edits.
  void updateUser(UserProfileState user) {
    state = state.copyWith(user: user);
    _syncCacheScope(user);
    unawaited(
      _cacheSessionSnapshot(
        user: user,
        verifiedProfile: state.verifiedProfile,
      ),
    );
  }

  void setUnreadConnectCount(int count) {
    final clamped = count < 0 ? 0 : count;
    if (state.unreadConnectCount != clamped) {
      state = state.copyWith(unreadConnectCount: clamped);
    }
  }

  void incrementUnreadConnect() {
    state = state.copyWith(unreadConnectCount: state.unreadConnectCount + 1);
  }

  void setActiveChatId(String? chatId) {
    if (!ref.mounted) return;
    ref.read(pushNotificationServiceProvider).activeChatId = chatId;
    if (chatId == null) {
      state = state.copyWith(clearActiveChatId: true);
    } else {
      state = state.copyWith(activeChatId: chatId);
    }
  }

  /// Calls `POST /auth/logout` best-effort, then clears local tokens and sockets.
  Future<void> logout() {
    final active = _logoutFuture;
    if (active != null) return active;
    final future = _runLogout().whenComplete(() {
      _logoutFuture = null;
    });
    _logoutFuture = future;
    return future;
  }

  Future<void> _runLogout() async {
    final tokenStorage = ref.read(tokenStorageProvider);
    final refreshToken = await tokenStorage.readRefreshToken();
    try {
      if (refreshToken != null && refreshToken.isNotEmpty) {
        await ref.read(apiClientProvider).postJson(
          '/auth/logout',
          data: <String, dynamic>{'refresh_token': refreshToken},
        );
      }
    } catch (_) {
      // Best-effort revocation; always clear local session.
    }
    await clearSessionLocally();
  }

  Future<void> clearSessionLocally() {
    final active = _clearSessionFuture;
    if (active != null) return active;
    final future = _runClearSessionLocally().whenComplete(() {
      _clearSessionFuture = null;
    });
    _clearSessionFuture = future;
    return future;
  }

  Future<void> _runClearSessionLocally() async {
    await ref.read(realtimeServiceProvider).disconnect();
    await ref.read(tokenStorageProvider).clearTokens();
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs?.remove(_cachedUserKey);
    await prefs?.remove(_cachedSessionKey);
    await ref.read(localCacheStoreProvider).clearUserCaches();
    ref.read(localCacheStoreProvider).setUserScope(null);
    try {
      PaintingBinding.instance.imageCache.clear();
      PaintingBinding.instance.imageCache.clearLiveImages();
    } catch (_) {}
    unawaited(DiskImageCache.instance.clear());
    unawaited(ref.read(mediaUploadServiceProvider).clearAudioCache());
    // `clearOnLogout` marks push service unauthenticated synchronously before
    // awaiting FCM token deletion, so logout navigation doesn't stall on FCM.
    unawaited(ref.read(pushNotificationServiceProvider).clearOnLogout());
    state = const SessionState(
      status: SessionStatus.unauthenticated,
      isBootstrapping: false,
    );
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);
