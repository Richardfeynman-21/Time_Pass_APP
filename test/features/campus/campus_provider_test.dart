import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/campus/domain/models/campus_models.dart';
import 'package:trashly/features/campus/presentation/providers/campus_provider.dart';

import '../../helpers/fake_api_client.dart';

void main() {
  group('CampusNotifier', () {
    Future<ProviderContainer> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(campusProvider.notifier).loadAll();
      return container;
    }

    test('loads Events tab active and seeded campus items from backend',
        () async {
      final container = await createLoadedContainer();

      final state = container.read(campusProvider);
      expect(state.activeTab, CampusHubTab.events);
      expect(state.events, isNotEmpty);
      expect(state.questions, isNotEmpty);
      expect(state.opportunities, isNotEmpty);
      expect(state.remindedEventIds, isEmpty);
      expect(state.savedOpportunityIds, isEmpty);
    });

    test('selectTab switches activeTab across Events, Ask Alumni, and Opportunities',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);

      notifier.selectTab(CampusHubTab.askAlumni);
      expect(container.read(campusProvider).activeTab, CampusHubTab.askAlumni);

      notifier.selectTab(CampusHubTab.opportunities);
      expect(
        container.read(campusProvider).activeTab,
        CampusHubTab.opportunities,
      );

      notifier.selectTab(CampusHubTab.events);
      expect(container.read(campusProvider).activeTab, CampusHubTab.events);
    });

    test('toggleEventReminder persists remindedEventIds across tab switches',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final firstEventId = container.read(campusProvider).events.first.id;

      await notifier.toggleEventReminder(firstEventId);
      expect(
        container.read(campusProvider).isEventReminded(firstEventId),
        isTrue,
      );

      notifier.selectTab(CampusHubTab.askAlumni);
      notifier.selectTab(CampusHubTab.opportunities);
      notifier.selectTab(CampusHubTab.events);

      expect(
        container.read(campusProvider).isEventReminded(firstEventId),
        isTrue,
      );

      await notifier.toggleEventReminder(firstEventId);
      expect(
        container.read(campusProvider).isEventReminded(firstEventId),
        isFalse,
      );
    });

    test('submitAlumniQuestion rejects blank input and prepends valid questions',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final initialCount = container.read(campusProvider).questions.length;

      final rejected = await notifier.submitAlumniQuestion(
        topic: 'Placements',
        targetMentor: '2022 CSE',
        question: '   ',
      );
      expect(rejected, isFalse);
      expect(container.read(campusProvider).questions.length, initialCount);

      final accepted = await notifier.submitAlumniQuestion(
        topic: '',
        targetMentor: '',
        question: 'How early should we reach out for summer research referrals?',
      );
      expect(accepted, isTrue);

      final questions = container.read(campusProvider).questions;
      expect(questions.length, initialCount + 1);
      expect(
        questions.first.question,
        'How early should we reach out for summer research referrals?',
      );
      expect(questions.first.topic, 'General');
      expect(questions.first.targetMentor, 'NITW Alumni Panel');
      expect(questions.first.timeAgo, 'Just now');
    });

    test('toggleSavedOpportunity persists savedOpportunityIds across tab switches',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final firstOppId = container.read(campusProvider).opportunities.first.id;

      await notifier.toggleSavedOpportunity(firstOppId);
      expect(
        container.read(campusProvider).isOpportunitySaved(firstOppId),
        isTrue,
      );

      notifier.selectTab(CampusHubTab.events);
      notifier.selectTab(CampusHubTab.opportunities);

      expect(
        container.read(campusProvider).isOpportunitySaved(firstOppId),
        isTrue,
      );

      await notifier.toggleSavedOpportunity(firstOppId);
      expect(
        container.read(campusProvider).isOpportunitySaved(firstOppId),
        isFalse,
      );
    });

    test('event reminders toggle independently per event and update state cleanly',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(campusProvider.notifier);
      final events = container.read(campusProvider).events;
      expect(events.length, greaterThanOrEqualTo(2));

      final firstId = events[0].id;
      final secondId = events[1].id;

      await notifier.toggleEventReminder(firstId);
      expect(container.read(campusProvider).isEventReminded(firstId), isTrue);
      expect(container.read(campusProvider).isEventReminded(secondId), isFalse);

      await notifier.toggleEventReminder(secondId);
      expect(container.read(campusProvider).isEventReminded(firstId), isTrue);
      expect(container.read(campusProvider).isEventReminded(secondId), isTrue);

      await notifier.toggleEventReminder(firstId);
      expect(container.read(campusProvider).isEventReminded(firstId), isFalse);
      expect(container.read(campusProvider).isEventReminded(secondId), isTrue);
    });
  });
}
