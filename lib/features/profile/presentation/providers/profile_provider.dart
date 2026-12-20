import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/cache/local_cache_store.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/session/session_provider.dart';
import '../../../auth/domain/models/auth_models.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/models/profile_models.dart';

/// Notifier managing deck presets and selectable tag pools via `GET /connect/deck-presets`.
class DeckPresetsNotifier extends Notifier<DeckPresetsBundle> {
  @override
  DeckPresetsBundle build() => const DeckPresetsBundle();

  Future<void> loadPresets({bool force = false}) async {
    if (state.isLoading) return;
    if (!force && state.presets.isNotEmpty) return;
    final cache = ref.read(localCacheStoreProvider);
    if (!force) {
      final cached = cache.readJson<Map<String, dynamic>>(
        'connect_deck_presets_v1',
        maxAge: const Duration(hours: 24),
        userScoped: false,
        parser: (data) => Map<String, dynamic>.from(data as Map),
      );
      if (cached != null) {
        state = DeckPresetsBundle.fromJson(cached.value);
        if (!cached.isExpired && state.presets.isNotEmpty) {
          return;
        }
      }
    }
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final json = await ref.read(apiClientProvider).getJson('/connect/deck-presets');
      unawaited(
        cache.writeJson('connect_deck_presets_v1', json, userScoped: false),
      );
      state = DeckPresetsBundle.fromJson(json);
    } on ApiException catch (error) {
      state = state.copyWith(isLoading: false, errorMessage: error.message);
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load deck presets.',
      );
    }
  }
}

final deckPresetsProvider =
    NotifierProvider<DeckPresetsNotifier, DeckPresetsBundle>(
  DeckPresetsNotifier.new,
);

/// Notifier managing user profile, match deck customization, privacy, and preferences.
class ProfileNotifier extends Notifier<UserProfileState> {
  static const Duration _profileFreshnessWindow = Duration(seconds: 60);

  Future<String?>? _refreshProfileFuture;
  DateTime? _lastFetchedAt;
  bool _isUpdatingHandle = false;
  bool _isUpdatingBio = false;
  bool _isUpdatingAvatar = false;
  bool _isSavingDeck = false;
  bool _isUpdatingAboutMe = false;
  bool _isUpdatingPrivacy = false;
  bool _isUpdatingNotifications = false;
  bool _isSubmittingFeedback = false;
  bool _isDeletingAccount = false;

  @override
  UserProfileState build() {
    ref.listen<SessionStatus>(
      sessionProvider.select((s) => s.status),
      (prev, next) {
        if (next == SessionStatus.authenticated &&
            prev != SessionStatus.authenticated) {
          _lastFetchedAt = DateTime.now();
        } else if (next == SessionStatus.unauthenticated) {
          _lastFetchedAt = null;
        }
      },
    );
    final user = ref.watch(sessionProvider.select((s) => s.user));
    if (_lastFetchedAt == null &&
        user.handle.isNotEmpty &&
        ref.read(sessionProvider).status == SessionStatus.authenticated) {
      _lastFetchedAt = DateTime.now();
    }
    return user;
  }

  /// Fetches `GET /users/me` and syncs the unified session state.
  Future<String?> refreshProfile({bool force = false}) {
    if (!force &&
        state.handle.isNotEmpty &&
        _lastFetchedAt != null &&
        DateTime.now().difference(_lastFetchedAt!) < _profileFreshnessWindow) {
      return Future<String?>.value(null);
    }
    final inFlight = _refreshProfileFuture;
    if (inFlight != null) return inFlight;

    final future = _performRefreshProfile();
    _refreshProfileFuture = future;
    future.whenComplete(() {
      if (identical(_refreshProfileFuture, future)) {
        _refreshProfileFuture = null;
      }
    });
    return future;
  }

  Future<String?> _performRefreshProfile() async {
    try {
      final json = await ref.read(apiClientProvider).getJson('/users/me');
      if (!ref.mounted) return null;
      _lastFetchedAt = DateTime.now();
      final user = UserProfileState.fromJson(json);
      state = user;
      ref.read(sessionProvider.notifier).updateUser(user);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Unable to refresh profile.';
    }
  }

  /// Validates `^[a-zA-Z0-9_]{3,20}$` and saves via `PATCH /users/me/handle`.
  Future<String?> updateHandle(String rawHandle) async {
    if (_isUpdatingHandle) return null;
    final cleaned = rawHandle.trim().replaceFirst(RegExp(r'^@+'), '');
    final syntax = AuthNotifier.validateHandleSyntax(cleaned);
    if (syntax != HandleAvailability.available) {
      return switch (syntax) {
        HandleAvailability.tooShort =>
          'Handle must be at least ${AuthNotifier.minHandleLength} characters.',
        HandleAvailability.invalid =>
          'Use ${AuthNotifier.minHandleLength}–${AuthNotifier.maxHandleLength} letters, numbers, or underscores.',
        HandleAvailability.taken => 'That handle is already taken.',
        HandleAvailability.available => null,
      };
    }

    _isUpdatingHandle = true;
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/handle',
        data: <String, dynamic>{'handle': cleaned},
      );
      if (!ref.mounted) return null;
      final updatedHandle =
          (json['handle'] as String? ?? cleaned).replaceFirst(RegExp(r'^@+'), '');
      final updated = state.copyWith(handle: updatedHandle);
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not update handle. Please try again.';
    } finally {
      _isUpdatingHandle = false;
    }
  }

  /// Saves bio (`<= 120` chars) via `PATCH /users/me`.
  Future<String?> updateBio(String bio) async {
    if (_isUpdatingBio) return null;
    final trimmed = bio.trim();
    if (trimmed.isEmpty) {
      return 'Bio cannot be empty.';
    }
    if (trimmed.length > 120) {
      return 'Bio must be 120 characters or less.';
    }
    _isUpdatingBio = true;
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me',
        data: <String, dynamic>{'bio': trimmed},
      );
      if (!ref.mounted) return null;
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(bio: trimmed);
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not update bio.';
    } finally {
      _isUpdatingBio = false;
    }
  }

  /// Saves avatar emoji via `PATCH /users/me`.
  Future<String?> updateAvatarEmoji(String emoji) async {
    if (_isUpdatingAvatar) return null;
    _isUpdatingAvatar = true;
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me',
        data: <String, dynamic>{'avatar_emoji': emoji},
      );
      if (!ref.mounted) return null;
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(avatarEmoji: emoji);
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not update avatar.';
    } finally {
      _isUpdatingAvatar = false;
    }
  }

  /// Saves deck customization via `PUT /users/me/deck`.
  Future<String?> saveDeckCustomization({
    required String activeDeckId,
    required String promptLabel,
    required String promptAnswer,
    String secondPromptLabel = '',
    String secondPromptAnswer = '',
    required List<String> chips,
    required bool showInConnect,
  }) async {
    if (ref.read(sessionProvider).isGenderMissing) {
      return 'Account gender is required to access or create your Match Deck.';
    }
    if (_isSavingDeck) return null;
    final trimmedPrompt = promptLabel.trim();
    final trimmedAnswer = promptAnswer.trim();
    final trimmedSecondPrompt = secondPromptLabel.trim();
    final trimmedSecondAnswer = secondPromptAnswer.trim();
    if (trimmedPrompt.isEmpty) {
      return 'Please choose or enter a lead prompt.';
    }
    if (trimmedAnswer.isEmpty) {
      return 'Please enter your prompt answer.';
    }
    if (trimmedAnswer.length > 110 || trimmedSecondAnswer.length > 110) {
      return 'Prompt answer must be 110 characters or less.';
    }
    if (chips.isEmpty || chips.length > 4) {
      return 'Select 1 to 4 vibe chips.';
    }

    _isSavingDeck = true;
    try {
      final json = await ref.read(apiClientProvider).putJson(
        '/users/me/deck',
        data: <String, dynamic>{
          'active_deck_id': activeDeckId,
          'lead_prompt_label': trimmedPrompt,
          'lead_prompt_answer': trimmedAnswer,
          if (trimmedSecondPrompt.isNotEmpty)
            'second_prompt_label': trimmedSecondPrompt,
          if (trimmedSecondAnswer.isNotEmpty)
            'second_prompt_answer': trimmedSecondAnswer,
          'vibe_chips': chips,
          'show_deck_in_connect': showInConnect,
        },
      );
      if (!ref.mounted) return null;
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(
              activeDeckId: activeDeckId,
              leadPromptLabel: trimmedPrompt,
              leadPromptAnswer: trimmedAnswer,
              secondPromptLabel: trimmedSecondPrompt,
              secondPromptAnswer: trimmedSecondAnswer,
              vibeChips: chips,
              showDeckInConnect: showInConnect,
            );
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not save match deck.';
    } finally {
      _isSavingDeck = false;
    }
  }

  /// Saves About Me interests via `PATCH /users/me/about`.
  Future<String?> updateAboutMe({
    required List<String> interests,
  }) async {
    if (_isUpdatingAboutMe) return null;
    if (interests.isEmpty || interests.length > 6) {
      return 'Select 1 to 6 interests.';
    }
    _isUpdatingAboutMe = true;
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/about',
        data: <String, dynamic>{
          'interests': interests,
        },
      );
      if (!ref.mounted) return null;
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(
              interests: interests,
            );
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not save About Me settings.';
    } finally {
      _isUpdatingAboutMe = false;
    }
  }

  /// Saves privacy controls via `PATCH /users/me/privacy`.
  Future<String?> updatePrivacy({
    required ProfileVisibilityMode visibilityMode,
    required bool mutualRevealEnabled,
    required bool hideBranchAndYear,
    required bool anonymousConfessionMode,
  }) async {
    if (_isUpdatingPrivacy) return null;
    _isUpdatingPrivacy = true;
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/privacy',
        data: <String, dynamic>{
          'visibility_mode': visibilityMode.name,
          'mutual_reveal_enabled': mutualRevealEnabled,
          'hide_branch_and_year': hideBranchAndYear,
          'anonymous_confession_mode': anonymousConfessionMode,
        },
      );
      if (!ref.mounted) return null;
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(
              visibilityMode: visibilityMode,
              mutualRevealEnabled: mutualRevealEnabled,
              hideBranchAndYear: hideBranchAndYear,
              anonymousConfessionMode: anonymousConfessionMode,
            );
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not save privacy settings.';
    } finally {
      _isUpdatingPrivacy = false;
    }
  }

  /// Saves notification preferences via `PATCH /users/me/notifications`.
  Future<String?> updateNotifications({
    bool? matches,
    bool? messages,
    bool? confessions,
  }) async {
    if (_isUpdatingNotifications) return null;
    final nextMatches = matches ?? state.notifMatches;
    final nextMessages = messages ?? state.notifMessages;
    final nextConfessions = confessions ?? state.notifConfessions;

    _isUpdatingNotifications = true;
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/notifications',
        data: <String, dynamic>{
          'notif_matches': nextMatches,
          'notif_messages': nextMessages,
          'notif_confessions': nextConfessions,
        },
      );
      if (!ref.mounted) return null;
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(
              notifMatches: nextMatches,
              notifMessages: nextMessages,
              notifConfessions: nextConfessions,
            );
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not save notification preferences.';
    } finally {
      _isUpdatingNotifications = false;
    }
  }

  /// Submits support feedback via `POST /support/feedback`.
  Future<String?> submitFeedback(String message) async {
    if (_isSubmittingFeedback) return null;
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return 'Please enter feedback before sending.';
    }
    _isSubmittingFeedback = true;
    try {
      await ref.read(apiClientProvider).postJson(
        '/support/feedback',
        data: <String, dynamic>{'message': trimmed},
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not send feedback right now.';
    } finally {
      _isSubmittingFeedback = false;
    }
  }

  /// Permanently deletes account via `DELETE /users/me` and clears session.
  Future<String?> deleteAccount() async {
    if (_isDeletingAccount) return null;
    _isDeletingAccount = true;
    try {
      await ref.read(apiClientProvider).deleteJson(
        '/users/me',
        data: <String, dynamic>{'confirm': true},
      );
      if (!ref.mounted) return null;
      await ref.read(sessionProvider.notifier).clearSessionLocally();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not delete account right now.';
    } finally {
      _isDeletingAccount = false;
    }
  }
}

final profileProvider =
    NotifierProvider<ProfileNotifier, UserProfileState>(ProfileNotifier.new);
