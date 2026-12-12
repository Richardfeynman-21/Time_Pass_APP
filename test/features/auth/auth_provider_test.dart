import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/auth/data/google_oauth_service.dart';
import 'package:trashly/features/auth/domain/models/auth_models.dart';
import 'package:trashly/features/auth/presentation/providers/auth_provider.dart';

import '../../helpers/fake_api_client.dart';

class _StubOAuthService implements GoogleOAuthService {
  _StubOAuthService(this.result);

  final OAuthAuthResult result;

  @override
  Future<OAuthAuthResult> authenticate(AuthPortalMode mode) async => result;

  @override
  void cancel() {}
}

void main() {
  group('AuthNotifier & AuthState', () {
    test('initializes in student mode with unauthenticated clean state', () {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final state = container.read(authProvider);
      expect(state.selectedMode, AuthPortalMode.student);
      expect(state.isSigningIn, isFalse);
      expect(state.isAuthenticated, isFalse);
      expect(state.verifiedProfile, isNull);
      expect(state.handle, isEmpty);
      expect(state.availability, HandleAvailability.tooShort);
      expect(state.canEnterCampus, isFalse);
    });

    test('selectMode toggles between student and alumni portal modes', () {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      notifier.selectMode(AuthPortalMode.alumni);
      expect(container.read(authProvider).selectedMode, AuthPortalMode.alumni);

      notifier.selectMode(AuthPortalMode.student);
      expect(container.read(authProvider).selectedMode, AuthPortalMode.student);
    });

    test('authenticateWithGoogleOAuth updates verifiedProfile from backend result',
        () async {
      const profile = VerifiedCampusProfile(
        genderLabel: 'Male',
        domainLabel: "@student.nitw.ac.in · Batch '25",
        cohortBadge: 'Permanently locked',
        mode: AuthPortalMode.student,
        email: 'ar25ecb0b08@student.nitw.ac.in',
        isNitwStudent: true,
      );
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final customOverrides = backend.overrides
          .where((o) => !o.toString().contains('GoogleOAuthService'))
          .toList();
      final container = ProviderContainer(
        overrides: <dynamic>[
          ...customOverrides,
          oauthServiceProvider.overrideWithValue(
            _StubOAuthService(
              const OAuthAuthResult(
                isAuthenticated: true,
                verifiedProfile: profile,
              ),
            ),
          ),
        ].cast(),
      );
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      final ok = await notifier.authenticateWithGoogleOAuth();

      expect(ok, isTrue);
      final state = container.read(authProvider);
      expect(state.isAuthenticated, isTrue);
      expect(state.isSigningIn, isFalse);
      expect(state.verifiedProfile?.email, 'ar25ecb0b08@student.nitw.ac.in');
      expect(state.verifiedProfile?.genderLabel, 'Male');
      expect(state.verifiedProfile?.isNitwStudent, isTrue);
    });

    test(
        'updateHandle validates empty, boundaries, tooShort, invalid, taken, and available',
        () async {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);

      notifier.updateHandle('');
      var state = container.read(authProvider);
      expect(state.availability, HandleAvailability.tooShort);
      expect(state.canEnterCampus, isFalse);

      notifier.updateHandle('ab');
      state = container.read(authProvider);
      expect(state.availability, HandleAvailability.tooShort);
      expect(state.canEnterCampus, isFalse);

      notifier.updateHandle('nit');
      await Future<void>.delayed(const Duration(milliseconds: 420));
      state = container.read(authProvider);
      expect(state.availability, HandleAvailability.available);
      expect(state.canEnterCampus, isTrue);

      notifier.updateHandle('a1234567890123456789');
      await Future<void>.delayed(const Duration(milliseconds: 420));
      state = container.read(authProvider);
      expect(state.handle.length, 20);
      expect(state.availability, HandleAvailability.available);
      expect(state.canEnterCampus, isTrue);

      notifier.updateHandle('a*b!');
      state = container.read(authProvider);
      expect(state.availability, HandleAvailability.invalid);
      expect(state.canEnterCampus, isFalse);

      notifier.updateHandle('twenty_one_characters');
      state = container.read(authProvider);
      expect(state.availability, HandleAvailability.invalid);
      expect(state.canEnterCampus, isFalse);

      for (final reserved in <String>['admin', 'NITW_Official', 'trashly_mod']) {
        notifier.updateHandle(reserved);
        await Future<void>.delayed(const Duration(milliseconds: 420));
        state = container.read(authProvider);
        expect(state.availability, HandleAvailability.taken);
        expect(state.canEnterCampus, isFalse);
      }

      notifier.updateHandle('campus_owl_26');
      await Future<void>.delayed(const Duration(milliseconds: 420));
      state = container.read(authProvider);
      expect(state.handle, 'campus_owl_26');
      expect(state.availability, HandleAvailability.available);
      expect(state.canEnterCampus, isTrue);
    });

    test('loadHandleSuggestions & regenerateHandle rotate across server suggestions',
        () async {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      await notifier.loadHandleSuggestions();

      var state = container.read(authProvider);
      expect(state.quickPickHandles, isNotEmpty);

      final firstHandle = state.handle;
      await notifier.regenerateHandle();
      state = container.read(authProvider);
      expect(state.availability, HandleAvailability.available);
      expect(state.canEnterCampus, isTrue);
      expect(state.handle, isNot(equals(firstHandle)));

      notifier.selectQuickPick('mess_critic');
      state = container.read(authProvider);
      expect(state.handle, 'mess_critic');
      expect(state.availability, HandleAvailability.available);
      expect(state.canEnterCampus, isTrue);
    });

    test('submitIdentity returns false when invalid and true when valid',
        () async {
      final backend = TestBackendBundle(authenticated: false, onboarded: false);
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);

      final notifier = container.read(authProvider.notifier);
      notifier.updateHandle('x');
      expect(await notifier.submitIdentity(), isFalse);
      expect(container.read(authProvider).errorMessage, isNotNull);

      notifier.updateHandle('valid_handle_26');
      expect(await notifier.submitIdentity(), isTrue);
      expect(container.read(authProvider).errorMessage, isNull);
    });
  });
}
