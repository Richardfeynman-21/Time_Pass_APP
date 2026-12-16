import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/app_config.dart';
import '../../../../core/demo/demo_backend_adapter.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/session/session_provider.dart';
import '../../../profile/domain/models/profile_models.dart';
import '../../data/google_oauth_service.dart';
import '../../domain/models/auth_models.dart';

/// Runtime flag (`--dart-define=DEMO_AUTH=true`), strictly `false` by default.
const bool kDemoAuthMode = AppConfig.demoAuthMode;

/// Dependency-injected Google OAuth 2.0 client (demo or production backend).
final Provider<GoogleOAuthService> oauthServiceProvider =
    Provider<GoogleOAuthService>(
  (ref) {
    if (kDemoAuthMode) {
      return DemoGoogleOAuthService(
        demoBackend: ref.watch(demoBackendProvider),
      );
    }
    return ApiGoogleOAuthService(apiClient: ref.watch(apiClientProvider));
  },
);

/// Riverpod 3.x notifier managing Google sign-in mode and handle onboarding.
class AuthNotifier extends Notifier<AuthState> {
  static const int minHandleLength = 3;
  static const int maxHandleLength = 20;

  static final RegExp _handlePattern = RegExp(r'^[a-zA-Z0-9_]+$');

  Timer? _checkDebounceTimer;
  int _checkSequence = 0;
  Future<void>? _suggestionsFuture;
  bool _isRegenerating = false;
  bool _isSubmittingAlumni = false;

  @override
  AuthState build() {
    ref.onDispose(() {
      _checkDebounceTimer?.cancel();
    });
    ref.listen<(SessionStatus, VerifiedCampusProfile?, String)>(
      sessionProvider.select(
        (s) => (s.status, s.verifiedProfile, s.user.handle),
      ),
      (previous, next) {
        final (status, verified, handle) = next;
        final isAuthed = status == SessionStatus.authenticated ||
            status == SessionStatus.onboarding;
        if (status == SessionStatus.unauthenticated) {
          state = AuthState(
            selectedMode: state.selectedMode,
            isSigningIn: false,
            isAuthenticated: false,
            verifiedProfile: null,
            handle: '',
            availability: HandleAvailability.tooShort,
            quickPickHandles: const <String>[],
          );
          return;
        }
        state = state.copyWith(
          selectedMode: verified?.mode ?? state.selectedMode,
          isAuthenticated: isAuthed,
          verifiedProfile: verified ?? state.verifiedProfile,
          handle: state.handle.isEmpty && handle.isNotEmpty ? handle : null,
          availability: state.handle.isEmpty && handle.isNotEmpty
              ? validateHandleSyntax(handle)
              : null,
        );
      },
    );
    final session = ref.read(sessionProvider);
    final currentHandle = session.user.handle;
    return AuthState(
      selectedMode: session.verifiedProfile?.mode ?? AuthPortalMode.student,
      isSigningIn: false,
      isAuthenticated: session.status == SessionStatus.authenticated ||
          session.status == SessionStatus.onboarding,
      verifiedProfile: session.verifiedProfile,
      handle: currentHandle,
      availability: currentHandle.isEmpty
          ? HandleAvailability.tooShort
          : validateHandleSyntax(currentHandle),
      quickPickHandles: const <String>[],
    );
  }

  /// Validates handle characters (`[a-zA-Z0-9_]`) and length (`3..20`).
  static HandleAvailability validateHandleSyntax(String raw) {
    if (raw.length > maxHandleLength) {
      return HandleAvailability.invalid;
    }
    if (raw.isNotEmpty && !_handlePattern.hasMatch(raw)) {
      return HandleAvailability.invalid;
    }
    if (raw.length < minHandleLength) {
      return HandleAvailability.tooShort;
    }
    return HandleAvailability.available;
  }

  void selectMode(AuthPortalMode mode) {
    if (state.selectedMode == mode) return;
    state = state.copyWith(
      selectedMode: mode,
      clearErrorMessage: true,
    );
  }

  /// Authenticates via the Google OAuth 2.0 backend and saves JWT tokens.
  Future<bool> authenticateWithGoogleOAuth() async {
    if (state.isSigningIn) return false;
    if (state.selectedMode == AuthPortalMode.alumni) {
      state = state.copyWith(
        isSigningIn: false,
        isAuthenticated: false,
        errorMessage: 'Alumni login is coming soon.',
      );
      return false;
    }

    state = state.copyWith(
      isSigningIn: true,
      clearErrorMessage: true,
    );

    final oauthService = ref.read(oauthServiceProvider);
    final result = await oauthService.authenticate(state.selectedMode);

    if (result.isAuthenticated && result.verifiedProfile != null) {
      await ref.read(sessionProvider.notifier).onOAuthAuthenticated(
            verifiedProfile: result.verifiedProfile!,
            tokens: result.tokens,
            onboarded: result.onboarded,
            user: result.user,
          );

      state = state.copyWith(
        isSigningIn: false,
        isAuthenticated: true,
        verifiedProfile: result.verifiedProfile,
        handle: result.user?.handle ?? state.handle,
        clearErrorMessage: true,
      );

      if (!result.onboarded) {
        unawaited(loadHandleSuggestions());
      }
      return true;
    }

    state = state.copyWith(
      isSigningIn: false,
      isAuthenticated: false,
      errorMessage:
          result.errorMessage ?? 'Google sign-in could not be verified.',
    );
    return false;
  }

  void cancelGoogleSignIn() {
    if (!state.isSigningIn) return;
    ref.read(oauthServiceProvider).cancel();
    state = state.copyWith(
      isSigningIn: false,
      clearErrorMessage: true,
    );
  }

  /// Updates handle text and runs debounced (350ms) `GET /users/handles/check`.
  void updateHandle(String raw) {
    final cleaned = raw.trim().replaceFirst(RegExp(r'^@+'), '');
    final syntaxStatus = validateHandleSyntax(cleaned);
    _checkDebounceTimer?.cancel();

    state = state.copyWith(
      handle: cleaned,
      availability: syntaxStatus,
      isCheckingHandle: syntaxStatus == HandleAvailability.available,
      clearErrorMessage: true,
    );

    if (syntaxStatus != HandleAvailability.available) {
      return;
    }

    final seq = ++_checkSequence;
    _checkDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(_checkHandleAvailability(cleaned, seq));
    });
  }

  Future<void> _checkHandleAvailability(String handle, int seq) async {
    try {
      final payload = await ref.read(apiClientProvider).getJson(
        '/users/handles/check',
        queryParameters: <String, dynamic>{'handle': handle},
      );
      if (seq != _checkSequence || state.handle != handle) return;

      final availabilityStr = payload['availability'] as String? ?? 'available';
      final parsed = switch (availabilityStr) {
        'available' => HandleAvailability.available,
        'tooShort' => HandleAvailability.tooShort,
        'taken' => HandleAvailability.taken,
        _ => HandleAvailability.invalid,
      };
      state = state.copyWith(
        availability: parsed,
        isCheckingHandle: false,
      );
    } on ApiException catch (error) {
      if (seq != _checkSequence || state.handle != handle) return;
      state = state.copyWith(
        isCheckingHandle: false,
        availability: error.isHandleTaken
            ? HandleAvailability.taken
            : state.availability,
        errorMessage: error.message,
      );
    } catch (_) {
      if (seq != _checkSequence || state.handle != handle) return;
      state = state.copyWith(isCheckingHandle: false);
    }
  }

  /// Loads live handle suggestions via `GET /users/handles/suggestions?count=4`.
  Future<void> loadHandleSuggestions({bool pickFirstIfEmpty = true}) {
    final active = _suggestionsFuture;
    if (active != null) return active;

    final future =
        _loadHandleSuggestionsImpl(pickFirstIfEmpty: pickFirstIfEmpty)
            .whenComplete(() {
      _suggestionsFuture = null;
    });
    _suggestionsFuture = future;
    return future;
  }

  Future<void> _loadHandleSuggestionsImpl({bool pickFirstIfEmpty = true}) async {
    try {
      final payload = await ref.read(apiClientProvider).getJson(
        '/users/handles/suggestions',
        queryParameters: <String, dynamic>{'count': 4},
      );
      if (!ref.mounted) return;
      final rawHandles =
          payload['handles'] as List<dynamic>? ?? const <dynamic>[];
      final suggestions = rawHandles
          .map((e) => e.toString().replaceFirst(RegExp(r'^@+'), ''))
          .where((h) => validateHandleSyntax(h) == HandleAvailability.available)
          .toList(growable: false);

      if (suggestions.isEmpty) return;

      final shouldFill = pickFirstIfEmpty && state.handle.isEmpty;
      state = state.copyWith(
        quickPickHandles: suggestions.take(3).toList(growable: false),
        handle: shouldFill ? suggestions.first : state.handle,
        availability:
            shouldFill ? HandleAvailability.available : state.availability,
      );
    } catch (_) {
      // Leave user free to type a custom handle if suggestions fail.
    }
  }

  void selectQuickPick(String handle) {
    _checkDebounceTimer?.cancel();
    final cleaned = handle.trim().replaceFirst(RegExp(r'^@+'), '');
    state = state.copyWith(
      handle: cleaned,
      availability: validateHandleSyntax(cleaned),
      isCheckingHandle: false,
      clearErrorMessage: true,
    );
  }

  /// Fetches fresh server suggestions via `GET /users/handles/suggestions`
  /// and rotates to an available handle.
  Future<void> regenerateHandle() async {
    if (_isRegenerating) return;
    _isRegenerating = true;
    _checkDebounceTimer?.cancel();
    try {
      final payload = await ref.read(apiClientProvider).getJson(
        '/users/handles/suggestions',
        queryParameters: <String, dynamic>{'count': 4},
      );
      if (!ref.mounted) return;
      final rawHandles =
          payload['handles'] as List<dynamic>? ?? const <dynamic>[];
      final suggestions = rawHandles
          .map((e) => e.toString().replaceFirst(RegExp(r'^@+'), ''))
          .where((h) => validateHandleSyntax(h) == HandleAvailability.available)
          .toList(growable: false);

      if (suggestions.isEmpty) return;
      final nextHandle = suggestions.firstWhere(
        (h) => h != state.handle,
        orElse: () => suggestions.first,
      );
      state = state.copyWith(
        handle: nextHandle,
        availability: HandleAvailability.available,
        quickPickHandles: suggestions.skip(1).take(3).isNotEmpty
            ? suggestions.skip(1).take(3).toList(growable: false)
            : suggestions.take(3).toList(growable: false),
        isCheckingHandle: false,
        clearErrorMessage: true,
      );
    } on ApiException catch (error) {
      if (!ref.mounted) return;
      state = state.copyWith(errorMessage: error.message);
    } catch (_) {
    } finally {
      _isRegenerating = false;
    }
  }

  /// Persists chosen handle via `POST /users/onboarding`.
  Future<bool> submitIdentity() async {
    final syntax = validateHandleSyntax(state.handle);
    if (state.isSigningIn ||
        state.isSubmitting ||
        syntax != HandleAvailability.available ||
        state.availability != HandleAvailability.available) {
      final message = switch (state.availability) {
        HandleAvailability.tooShort =>
          'Handle must be at least $minHandleLength characters.',
        HandleAvailability.taken =>
          'That handle is already taken. Choose another.',
        HandleAvailability.invalid =>
          'Use $minHandleLength–$maxHandleLength letters, numbers, or underscores.',
        HandleAvailability.available => 'Please wait while verifying handle.',
      };
      state = state.copyWith(
        availability: syntax == HandleAvailability.available
            ? state.availability
            : syntax,
        errorMessage: message,
      );
      return false;
    }

    state = state.copyWith(isSubmitting: true, clearErrorMessage: true);
    try {
      final response = await ref.read(apiClientProvider).postJson(
        '/users/onboarding',
        data: <String, dynamic>{'handle': state.handle},
      );
      final userJson = response['user'] as Map<String, dynamic>?;
      final user = userJson != null
          ? UserProfileState.fromJson(userJson)
          : ref.read(sessionProvider).user.copyWith(handle: state.handle);

      await ref.read(sessionProvider.notifier).completeOnboarding(user);
      state = state.copyWith(
        isSubmitting: false,
        isAuthenticated: true,
        handle: user.handle,
        availability: HandleAvailability.available,
        clearErrorMessage: true,
      );
      return true;
    } on ApiException catch (error) {
      state = state.copyWith(
        isSubmitting: false,
        availability: error.isHandleTaken
            ? HandleAvailability.taken
            : state.availability,
        errorMessage: error.message,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: 'Could not save your identity. Please try again.',
      );
      return false;
    }
  }

  /// Submits alumni degree/roll verification doc via `POST /auth/alumni/verify`.
  Future<String?> submitAlumniVerification({
    File? document,
    String? graduationYear,
    String? rollNumber,
  }) async {
    if (_isSubmittingAlumni) return null;
    _isSubmittingAlumni = true;
    try {
      final formMap = <String, dynamic>{
        if (graduationYear != null && graduationYear.trim().isNotEmpty)
          'graduation_year': graduationYear.trim(),
        if (rollNumber != null && rollNumber.trim().isNotEmpty)
          'roll_number': rollNumber.trim(),
      };
      if (document != null) {
        formMap['document'] = await MultipartFile.fromFile(document.path);
      }
      final response = await ref.read(apiClientProvider).postMultipart(
            '/auth/alumni/verify',
            formData: FormData.fromMap(formMap),
          );
      return response['verification_status'] as String? ?? 'pending';
    } on ApiException catch (error) {
      state = state.copyWith(errorMessage: error.message);
      return null;
    } catch (_) {
      return null;
    } finally {
      _isSubmittingAlumni = false;
    }
  }
}

/// Global auth and identity onboarding state provider.
final NotifierProvider<AuthNotifier, AuthState> authProvider =
    NotifierProvider<AuthNotifier, AuthState>(AuthNotifier.new);
