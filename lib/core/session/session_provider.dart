import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/domain/models/auth_models.dart';
import '../../features/profile/domain/models/profile_models.dart';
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
  Future<void>? _bootstrapFuture;
  Future<void>? _logoutFuture;
  Future<void>? _clearSessionFuture;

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
      state = const SessionState(
        status: SessionStatus.unauthenticated,
        isBootstrapping: false,
      );
      return;
    }

    try {
      final mePayload = await ref.read(apiClientProvider).getJson('/auth/me');
      _applyAuthMePayload(mePayload);
      unawaited(ref.read(realtimeServiceProvider).connect(tokens.accessToken));
      if (state.status == SessionStatus.authenticated) {
        unawaited(
          ref.read(pushNotificationServiceProvider).requestPermissionAndRegisterToken(),
        );
      }
    } on ApiException catch (error) {
      if (error.isUnauthorized) {
        await clearSessionLocally();
      } else {
        _restoreCachedFallback();
      }
    } catch (_) {
      _restoreCachedFallback();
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
      unawaited(_cacheUser(user));
    }
  }

  void _restoreCachedFallback() {
    final prefs = ref.read(sharedPreferencesProvider);
    final raw = prefs?.getString(_cachedUserKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final cachedUser = UserProfileState.fromJson(decoded);
        if (cachedUser.handle.isNotEmpty) {
          state = state.copyWith(
            status: SessionStatus.authenticated,
            user: cachedUser,
            isBootstrapping: false,
          );
          unawaited(ref.read(realtimeServiceProvider).connect());
          return;
        }
      } catch (_) {}
    }
    state = state.copyWith(
      status: SessionStatus.authenticated,
      isBootstrapping: false,
    );
  }

  Future<void> _cacheUser(UserProfileState user) async {
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs == null) return;
    await prefs.setString(_cachedUserKey, jsonEncode(user.toJson()));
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
      unawaited(_cacheUser(resolvedUser));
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
    await _cacheUser(user);
    unawaited(ref.read(realtimeServiceProvider).connect());
    unawaited(
      ref.read(pushNotificationServiceProvider).requestPermissionAndRegisterToken(),
    );
  }

  /// Updates the cached [UserProfileState] across the app after profile edits.
  void updateUser(UserProfileState user) {
    state = state.copyWith(user: user);
    unawaited(_cacheUser(user));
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
    await ref.read(pushNotificationServiceProvider).clearOnLogout();
    state = const SessionState(
      status: SessionStatus.unauthenticated,
      isBootstrapping: false,
    );
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, SessionState>(
  SessionNotifier.new,
);
