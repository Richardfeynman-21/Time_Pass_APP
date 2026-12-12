import 'dart:async';

import 'package:flutter/services.dart';

import '../../../core/demo/demo_backend_adapter.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_storage.dart';
import '../../profile/domain/models/profile_models.dart';
import '../domain/models/auth_models.dart';

/// Result returned by a Google OAuth 2.0 backend verification attempt.
class OAuthAuthResult {
  const OAuthAuthResult({
    required this.isAuthenticated,
    this.verifiedProfile,
    this.tokens,
    this.onboarded = false,
    this.user,
    this.errorMessage,
  });

  final bool isAuthenticated;
  final VerifiedCampusProfile? verifiedProfile;
  final AuthTokens? tokens;
  final bool onboarded;
  final UserProfileState? user;
  final String? errorMessage;
}

/// Contract for authenticating a Trashly user via Google OAuth 2.0.
abstract class GoogleOAuthService {
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode);

  void cancel();
}

/// Connects to the production REST backend Google OAuth 2.0 flow.
///
/// Calls `POST /auth/google/start`, opens Google's consent screen in the
/// system browser via [MethodChannel] (`com.trashly.app/oauth`), listens for
/// the `trashly://auth/callback` deep link, and polls `GET /auth/session/{id}`.
class ApiGoogleOAuthService implements GoogleOAuthService {
  ApiGoogleOAuthService({required this._apiClient});

  static const MethodChannel _channel = MethodChannel('com.trashly.app/oauth');
  static const Duration _pollInterval = Duration(milliseconds: 1500);
  static const Duration _overallTimeout = Duration(minutes: 3);

  final ApiClient _apiClient;
  bool _cancelled = false;
  Completer<String?>? _deepLinkCompleter;

  @override
  void cancel() {
    _cancelled = true;
    final completer = _deepLinkCompleter;
    if (completer != null && !completer.isCompleted) {
      completer.complete(null);
    }
  }

  @override
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode) async {
    _cancelled = false;
    _installDeepLinkHandler();

    try {
      final startPayload = await _apiClient.postJson(
        '/auth/google/start',
        data: <String, dynamic>{'mode': mode.name},
        skipAuth: true,
      );

      final sessionId = startPayload['session_id'] as String?;
      final authUrl = startPayload['auth_url'] as String?;
      if (sessionId == null || authUrl == null) {
        return const OAuthAuthResult(
          isAuthenticated: false,
          errorMessage: 'Backend did not return a valid OAuth session.',
        );
      }

      _deepLinkCompleter = Completer<String?>();
      final opened = await _openExternalBrowser(authUrl);
      if (!opened) {
        return const OAuthAuthResult(
          isAuthenticated: false,
          errorMessage: 'Could not open system browser for Google OAuth.',
        );
      }

      final deadline = DateTime.now().add(_overallTimeout);
      while (!_cancelled && DateTime.now().isBefore(deadline)) {
        final deepLinkFuture = _deepLinkCompleter?.future;
        var wokeFromDeepLink = false;

        await Future.any<void>(<Future<void>>[
          Future<void>.delayed(_pollInterval),
          if (deepLinkFuture != null)
            deepLinkFuture.then((uri) {
              if (uri != null) {
                wokeFromDeepLink = true;
              }
            }),
        ]);

        if (_cancelled) break;

        if (_deepLinkCompleter?.isCompleted ?? false) {
          _deepLinkCompleter = Completer<String?>();
        }

        if (wokeFromDeepLink) {
          await Future<void>.delayed(const Duration(milliseconds: 200));
        }

        final sessionPayload = await _tryFetchSession(
          sessionId,
          retries: wokeFromDeepLink ? 4 : 1,
        );
        if (sessionPayload == null) {
          continue;
        }

        final status = sessionPayload['status'] as String?;
        if (status != null && status != 'pending') {
          return _parseSessionResult(sessionPayload);
        }
      }

      if (_cancelled) {
        return const OAuthAuthResult(
          isAuthenticated: false,
          errorMessage: 'Google sign-in was cancelled.',
        );
      }

      return const OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: 'Google sign-in timed out. Please try again.',
      );
    } on ApiException catch (error) {
      return OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: error.message,
      );
    } catch (error) {
      return OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: 'OAuth error: $error',
      );
    } finally {
      _deepLinkCompleter = null;
    }
  }

  Future<Map<String, dynamic>?> _tryFetchSession(
    String sessionId, {
    required int retries,
  }) async {
    for (var attempt = 0; attempt < retries; attempt++) {
      if (_cancelled) return null;
      try {
        return await _apiClient.getJson(
          '/auth/session/$sessionId',
          skipAuth: true,
        );
      } on ApiException catch (error) {
        if (error.code == 'NETWORK_ERROR' && attempt + 1 < retries) {
          await Future<void>.delayed(const Duration(milliseconds: 350));
          continue;
        }
        if (error.code == 'NETWORK_ERROR') return null;
        rethrow;
      }
    }
    return null;
  }

  void _installDeepLinkHandler() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink') {
        final rawUri = call.arguments as String?;
        final completer = _deepLinkCompleter;
        if (completer != null && !completer.isCompleted) {
          completer.complete(rawUri);
        }
      }
    });
  }

  Future<bool> _openExternalBrowser(String url) async {
    try {
      final result = await _channel.invokeMethod<bool>(
        'openBrowser',
        <String, dynamic>{'url': url},
      );
      return result ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  OAuthAuthResult _parseSessionResult(Map<String, dynamic> payload) {
    final status = payload['status'] as String? ?? 'error';
    final userJson = payload['user'] as Map<String, dynamic>?;
    final gender = payload['gender'] as Map<String, dynamic>?;
    final profileJson = payload['verified_profile'] as Map<String, dynamic>?;

    final isSuccess = status == 'completed' || status == 'authenticated';
    if (isSuccess && profileJson != null) {
      final verified = VerifiedCampusProfile.fromJson(
        <String, dynamic>{
          ...profileJson,
          if (profileJson['email'] == null && userJson?['email'] != null)
            'email': userJson!['email'],
          if (profileJson['gender_label'] == null &&
              gender?['formatted_value'] != null)
            'gender_label': gender!['formatted_value'],
          if (profileJson['granted_scopes'] == null &&
              payload['granted_scopes'] != null)
            'granted_scopes': payload['granted_scopes'],
        },
      );

      final accessToken = payload['access_token'] as String? ?? '';
      final refreshToken = payload['refresh_token'] as String? ?? '';
      final tokens = accessToken.isNotEmpty
          ? AuthTokens(accessToken: accessToken, refreshToken: refreshToken)
          : null;

      final parsedUser =
          userJson != null ? UserProfileState.fromJson(userJson) : null;
      final onboarded = (userJson?['onboarded'] as bool?) ??
          ((parsedUser?.handle ?? '').isNotEmpty);

      return OAuthAuthResult(
        isAuthenticated: true,
        verifiedProfile: verified,
        tokens: tokens,
        onboarded: onboarded,
        user: parsedUser,
      );
    }

    if (status == 'cancelled') {
      return const OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: 'Google sign-in was cancelled.',
      );
    }

    final email = userJson?['email'] as String?;
    final genderLabel = gender?['formatted_value'] as String?;
    final baseError =
        payload['error_message'] as String? ?? 'Google verification failed.';

    final diagnosticParts = <String>[
      baseError,
      if (email != null && email.isNotEmpty) 'Account: $email',
      if (genderLabel != null && genderLabel.isNotEmpty)
        'People API Gender: $genderLabel',
    ];

    return OAuthAuthResult(
      isAuthenticated: false,
      errorMessage: diagnosticParts.join(' · '),
    );
  }
}

/// Offline Google OAuth 2.0 service used when `--dart-define=DEMO_AUTH=true`.
class DemoGoogleOAuthService implements GoogleOAuthService {
  DemoGoogleOAuthService({
    required this.demoBackend,
    this.delay = const Duration(milliseconds: 180),
  });

  final DemoBackendAdapter demoBackend;
  final Duration delay;
  bool _cancelled = false;

  @override
  void cancel() {
    _cancelled = true;
  }

  @override
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode) async {
    _cancelled = false;
    if (mode == AuthPortalMode.alumni) {
      return const OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: 'Alumni login is coming soon.',
      );
    }

    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (_cancelled) {
      return const OAuthAuthResult(
        isAuthenticated: false,
        errorMessage: 'Google sign-in was cancelled.',
      );
    }

    demoBackend.authenticated = true;
    return OAuthAuthResult(
      isAuthenticated: true,
      onboarded: demoBackend.onboarded,
      tokens: const AuthTokens(
        accessToken: 'demo-access-token',
        refreshToken: 'demo-refresh-token',
      ),
      verifiedProfile: VerifiedCampusProfile(
        genderLabel: demoBackend.verifiedProfileJson['gender_label'] as String? ??
            'Female',
        domainLabel: demoBackend.verifiedProfileJson['domain_label'] as String? ??
            "@student.nitw.ac.in · Class of '26",
        cohortBadge: demoBackend.verifiedProfileJson['cohort_badge'] as String? ??
            'Permanently locked',
        mode: AuthPortalMode.student,
        email: demoBackend.verifiedProfileJson['email'] as String? ??
            'student26@student.nitw.ac.in',
        isNitwStudent: true,
        grantedScopes: const <String>['openid', 'email', 'profile'],
      ),
      user: demoBackend.onboarded
          ? UserProfileState.fromJson(demoBackend.userJson)
          : null,
    );
  }
}

/// Backward-compatible alias for tests/references.
typedef FastApiGoogleOAuthService = ApiGoogleOAuthService;
