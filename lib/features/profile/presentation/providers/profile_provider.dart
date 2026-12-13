import 'package:flutter_riverpod/flutter_riverpod.dart';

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
    state = state.copyWith(isLoading: true, clearErrorMessage: true);
    try {
      final json = await ref.read(apiClientProvider).getJson('/connect/deck-presets');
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
  @override
  UserProfileState build() {
    return ref.watch(sessionProvider.select((s) => s.user));
  }

  /// Fetches `GET /users/me` and syncs the unified session state.
  Future<String?> refreshProfile() async {
    try {
      final json = await ref.read(apiClientProvider).getJson('/users/me');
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

    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/handle',
        data: <String, dynamic>{'handle': cleaned},
      );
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
    }
  }

  /// Saves bio (`<= 120` chars) via `PATCH /users/me`.
  Future<String?> updateBio(String bio) async {
    final trimmed = bio.trim();
    if (trimmed.isEmpty) {
      return 'Bio cannot be empty.';
    }
    if (trimmed.length > 120) {
      return 'Bio must be 120 characters or less.';
    }
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me',
        data: <String, dynamic>{'bio': trimmed},
      );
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
    }
  }

  /// Saves avatar emoji via `PATCH /users/me`.
  Future<String?> updateAvatarEmoji(String emoji) async {
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me',
        data: <String, dynamic>{'avatar_emoji': emoji},
      );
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
    }
  }

  /// Saves deck customization via `PUT /users/me/deck`.
  Future<String?> saveDeckCustomization({
    required String activeDeckId,
    required String promptLabel,
    required String promptAnswer,
    required List<String> chips,
    required bool showInConnect,
  }) async {
    final trimmedPrompt = promptLabel.trim();
    final trimmedAnswer = promptAnswer.trim();
    if (trimmedPrompt.isEmpty) {
      return 'Please choose or enter a lead prompt.';
    }
    if (trimmedAnswer.isEmpty) {
      return 'Please enter your prompt answer.';
    }
    if (trimmedAnswer.length > 110) {
      return 'Prompt answer must be 110 characters or less.';
    }
    if (chips.isEmpty || chips.length > 4) {
      return 'Select 1 to 4 vibe chips.';
    }

    try {
      final json = await ref.read(apiClientProvider).putJson(
        '/users/me/deck',
        data: <String, dynamic>{
          'active_deck_id': activeDeckId,
          'lead_prompt_label': trimmedPrompt,
          'lead_prompt_answer': trimmedAnswer,
          'vibe_chips': chips,
          'show_deck_in_connect': showInConnect,
        },
      );
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(
              activeDeckId: activeDeckId,
              leadPromptLabel: trimmedPrompt,
              leadPromptAnswer: trimmedAnswer,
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
    }
  }

  /// Saves About Me settings via `PATCH /users/me/about`.
  Future<String?> updateAboutMe({
    required String gender,
    required List<String> interests,
    required RelationshipPreference relationshipPreference,
  }) async {
    if (interests.isEmpty || interests.length > 6) {
      return 'Select 1 to 6 interests.';
    }
    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/about',
        data: <String, dynamic>{
          if (gender.trim().isNotEmpty) 'gender': gender.trim(),
          'interests': interests,
          'relationship_preference': relationshipPreference.name,
        },
      );
      final updated = json.containsKey('handle')
          ? UserProfileState.fromJson(json)
          : state.copyWith(
              gender: gender,
              interests: interests,
              relationshipPreference: relationshipPreference,
            );
      state = updated;
      ref.read(sessionProvider.notifier).updateUser(updated);
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not save About Me settings.';
    }
  }

  /// Saves privacy controls via `PATCH /users/me/privacy`.
  Future<String?> updatePrivacy({
    required ProfileVisibilityMode visibilityMode,
    required bool mutualRevealEnabled,
    required bool hideBranchAndYear,
    required bool anonymousConfessionMode,
  }) async {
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
    }
  }

  /// Saves notification preferences via `PATCH /users/me/notifications`.
  Future<String?> updateNotifications({
    bool? matches,
    bool? messages,
    bool? confessions,
  }) async {
    final nextMatches = matches ?? state.notifMatches;
    final nextMessages = messages ?? state.notifMessages;
    final nextConfessions = confessions ?? state.notifConfessions;

    try {
      final json = await ref.read(apiClientProvider).patchJson(
        '/users/me/notifications',
        data: <String, dynamic>{
          'notif_matches': nextMatches,
          'notif_messages': nextMessages,
          'notif_confessions': nextConfessions,
        },
      );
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
    }
  }

  /// Changes password via `POST /users/me/password`.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (newPassword.length < 8) {
      return 'New password must be at least 8 characters.';
    }
    try {
      await ref.read(apiClientProvider).postJson(
        '/users/me/password',
        data: <String, dynamic>{
          'current_password': currentPassword,
          'new_password': newPassword,
        },
      );
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not update password.';
    }
  }

  /// Submits support feedback via `POST /support/feedback`.
  Future<String?> submitFeedback(String message) async {
    final trimmed = message.trim();
    if (trimmed.isEmpty) {
      return 'Please enter feedback before sending.';
    }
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
    }
  }

  /// Permanently deletes account via `DELETE /users/me` and clears session.
  Future<String?> deleteAccount() async {
    try {
      await ref.read(apiClientProvider).deleteJson(
        '/users/me',
        data: <String, dynamic>{'confirm': true},
      );
      await ref.read(sessionProvider.notifier).clearSessionLocally();
      return null;
    } on ApiException catch (error) {
      return error.message;
    } catch (_) {
      return 'Could not delete account right now.';
    }
  }
}

final profileProvider =
    NotifierProvider<ProfileNotifier, UserProfileState>(ProfileNotifier.new);
