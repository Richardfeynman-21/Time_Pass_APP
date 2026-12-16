import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/connect/domain/models/connect_models.dart';
import 'package:trashly/features/connect/presentation/providers/connect_provider.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('ConnectNotifier', () {
    Future<ProviderContainer> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(connectProvider.notifier).loadDeck();
      return container;
    }

    test('loads Verified Students with 3 profiles beginning at @coffee_at_2am',
        () async {
      final container = await createLoadedContainer();
      final state = container.read(connectProvider);

      expect(state.selectedFilter, ConnectAudienceFilter.verifiedStudents);
      expect(state.profiles.length, 3);
      expect(state.remainingCount, 3);
      expect(state.activeProfile?.handle, '@coffee_at_2am');
      expect(
        state.visibleDeck.map((p) => p.handle).toList(),
        <String>['@coffee_at_2am', '@botanics_dept', '@zero_gravity'],
      );
    });

    test('passActiveProfile advances deck without looping infinitely',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      final first = await notifier.passActiveProfile();
      expect(first?.handle, '@coffee_at_2am');
      expect(
        container.read(connectProvider).activeProfile?.handle,
        '@botanics_dept',
      );
      expect(container.read(connectProvider).remainingCount, 2);

      final second = await notifier.passActiveProfile();
      expect(second?.handle, '@botanics_dept');
      expect(
        container.read(connectProvider).activeProfile?.handle,
        '@zero_gravity',
      );
      expect(container.read(connectProvider).remainingCount, 1);

      final third = await notifier.passActiveProfile();
      expect(third?.handle, '@zero_gravity');
      expect(container.read(connectProvider).activeProfile, isNull);
      expect(container.read(connectProvider).remainingCount, 0);

      final fourth = await notifier.passActiveProfile();
      expect(fourth, isNull);
      expect(container.read(connectProvider).activeProfile, isNull);
    });

    test('loads incoming Connect requests and supports accept & decline',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      expect(container.read(connectProvider).requestsCount, 2);
      expect(
        container.read(connectProvider).requests.map((r) => r.profile.handle),
        <String>['@midnight_synth', '@golden_hour_lens'],
      );

      final matchResult = await notifier.acceptRequest('req_1');
      expect(matchResult.isMutualMatch, isTrue);
      expect(matchResult.profile?.handle, '@midnight_synth');
      expect(matchResult.conversation, isNotNull);
      expect(container.read(connectProvider).requestsCount, 1);
      expect(container.read(connectProvider).lastMatchedHandle, '@midnight_synth');

      final declined = await notifier.declineRequest('req_2');
      expect(declined?.handle, '@golden_hour_lens');
      expect(container.read(connectProvider).requestsCount, 0);
    });

    test('likeActiveProfile sets lastMatchedHandle only on server mutual match',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      // @coffee_at_2am returns is_mutual_match: true from server
      final firstResult = await notifier.likeActiveProfile();
      expect(firstResult.profile?.handle, '@coffee_at_2am');
      expect(firstResult.isMutualMatch, isTrue);
      expect(
        container.read(connectProvider).lastMatchedHandle,
        '@coffee_at_2am',
      );
      expect(
        container.read(connectProvider).activeProfile?.handle,
        '@botanics_dept',
      );

      // @botanics_dept returns is_mutual_match: false from server
      final secondResult = await notifier.likeActiveProfile();
      expect(secondResult.profile?.handle, '@botanics_dept');
      expect(secondResult.isMutualMatch, isFalse);
      expect(container.read(connectProvider).lastMatchedHandle, isNull);
    });

    test('setFilter filters visibleDeck and resetDeck restores hidden/passed/liked',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      notifier.setFilter(ConnectAudienceFilter.stemAndOutdoors);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final filtered = container.read(connectProvider);
      expect(filtered.selectedFilter, ConnectAudienceFilter.stemAndOutdoors);
      expect(
        filtered.visibleDeck.map((p) => p.handle).toList(),
        <String>['@botanics_dept', '@zero_gravity'],
      );

      await notifier.passActiveProfile();
      expect(container.read(connectProvider).remainingCount, 1);

      notifier.setFilter(ConnectAudienceFilter.verifiedStudents);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(container.read(connectProvider).remainingCount, 3);

      await notifier.resetDeck();
      final reset = container.read(connectProvider);
      expect(reset.remainingCount, 3);
      expect(reset.activeProfile?.handle, '@coffee_at_2am');
    });

    test('hideActiveProfile and reportActiveProfile remove profiles cleanly',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      final hidden = await notifier.hideActiveProfile();
      expect(hidden?.handle, '@coffee_at_2am');
      expect(
        container.read(connectProvider).activeProfile?.handle,
        '@botanics_dept',
      );

      final reported = await notifier.reportActiveProfile();
      expect(reported?.handle, '@botanics_dept');
      expect(
        container.read(connectProvider).activeProfile?.handle,
        '@zero_gravity',
      );

      await notifier.resetDeck();
      final afterReset = container.read(connectProvider);
      // Hidden is restored on deck review, reported remains excluded.
      expect(
        afterReset.visibleDeck.map((p) => p.handle).toList(),
        <String>['@coffee_at_2am', '@zero_gravity'],
      );
    });

    test('nightOwls and movieAndMusic filters return expected matching profiles',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      notifier.setFilter(ConnectAudienceFilter.nightOwls);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(connectProvider).visibleDeck.map((p) => p.handle).toList(),
        <String>['@coffee_at_2am', '@zero_gravity'],
      );

      notifier.setFilter(ConnectAudienceFilter.movieAndMusic);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(
        container.read(connectProvider).visibleDeck.map((p) => p.handle).toList(),
        <String>['@coffee_at_2am', '@botanics_dept'],
      );
    });

    test('action methods are safe no-ops when deck is empty', () async {
      final container = await createLoadedContainer();
      final notifier = container.read(connectProvider.notifier);

      notifier.setFilter(ConnectAudienceFilter.stemAndOutdoors);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await notifier.passActiveProfile();
      await notifier.passActiveProfile();
      expect(container.read(connectProvider).activeProfile, isNull);

      expect(await notifier.passActiveProfile(), isNull);
      expect(await notifier.hideActiveProfile(), isNull);
      expect(await notifier.reportActiveProfile(), isNull);
      final likeResult = await notifier.likeActiveProfile();
      expect(likeResult.profile, isNull);
      expect(likeResult.isMutualMatch, isFalse);
    });
  });
}
