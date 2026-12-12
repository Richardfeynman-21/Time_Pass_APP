import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/confessions/presentation/providers/confession_provider.dart';

import '../../../helpers/fake_api_client.dart';

void main() {
  group('ConfessionsNotifier', () {
    Future<ProviderContainer> createLoadedContainer() async {
      final backend = TestBackendBundle();
      final container = ProviderContainer(overrides: backend.overrides);
      addTearDown(container.dispose);
      await container.read(confessionsProvider.notifier).loadConfessions();
      return container;
    }

    test('loads seeded confessions with collapsed guess drawer', () async {
      final container = await createLoadedContainer();

      final state = container.read(confessionsProvider);
      expect(state.confessions.length, greaterThanOrEqualTo(2));
      expect(state.expandedGuessCardId, isNull);
      expect(state.confessions.first.number, 204);
      expect(state.confessions.first.guessCount, 19);
    });

    test('toggleGuessDrawer opens and closes drawer for a confession',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(confessionsProvider.notifier);
      final firstId = container.read(confessionsProvider).confessions.first.id;
      final secondId = container.read(confessionsProvider).confessions[1].id;

      notifier.toggleGuessDrawer(firstId);
      expect(
        container.read(confessionsProvider).expandedGuessCardId,
        firstId,
      );

      notifier.toggleGuessDrawer(secondId);
      expect(
        container.read(confessionsProvider).expandedGuessCardId,
        secondId,
      );

      notifier.toggleGuessDrawer(secondId);
      expect(container.read(confessionsProvider).expandedGuessCardId, isNull);
    });

    test('submitGuess increments guessCount and appends guess to confession',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(confessionsProvider.notifier);
      final target = container.read(confessionsProvider).confessions.first;
      final initialCount = target.guessCount;
      final initialListLen = target.guesses.length;

      final emptyErr = await notifier.submitGuess(
        confessionId: target.id,
        rawGuess: '   ',
      );
      expect(emptyErr, isNotNull);
      expect(
        container.read(confessionsProvider).confessions.first.guessCount,
        initialCount,
      );

      final okErr = await notifier.submitGuess(
        confessionId: target.id,
        rawGuess: 'Rohan from CSE?',
      );
      expect(okErr, isNull);

      final updated = container.read(confessionsProvider).confessions.first;
      expect(updated.guessCount, initialCount + 1);
      expect(updated.guesses.length, initialListLen + 1);
      expect(
        updated.guesses.any((g) => g.guessText == 'Rohan from CSE?'),
        isTrue,
      );
    });

    test('publishConfession rejects invalid input and prepends valid clue',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(confessionsProvider.notifier);
      final initialLen = container.read(confessionsProvider).confessions.length;

      final phoneErr = await notifier.publishConfession(
        body: 'Call me 9876543210 right now',
        hostel: '1.8K',
        firstLetter: 'a',
        branch: 'CSE',
      );
      expect(phoneErr, isNotNull);
      expect(
        container.read(confessionsProvider).confessions.length,
        initialLen,
      );

      final rollErr = await notifier.publishConfession(
        body: 'Looking for 21CSB0A12 after class',
        hostel: '1.8K',
        firstLetter: 'a',
        branch: 'CSE',
      );
      expect(rollErr, isNotNull);
      expect(
        container.read(confessionsProvider).confessions.length,
        initialLen,
      );

      final successErr = await notifier.publishConfession(
        body: 'Whoever left the blue umbrella in LHC, kept it at the desk.',
        hostel: 'LH-A',
        firstLetter: 'm',
        branch: 'EEE',
      );
      expect(successErr, isNull);

      final nextState = container.read(confessionsProvider);
      expect(nextState.confessions.length, initialLen + 1);
      expect(nextState.confessions.first.firstLetterClue, 'M');
      expect(nextState.confessions.first.hostelClue, 'LH-A');
      expect(nextState.confessions.first.branchClue, 'EEE');
      expect(nextState.confessions.first.guessCount, 0);
      expect(nextState.confessions.first.guesses, isEmpty);
    });

    test('submitGuess and publishConfession reject obfuscated phone/roll IDs and clue-field doxxing',
        () async {
      final container = await createLoadedContainer();
      final notifier = container.read(confessionsProvider.notifier);
      final target = container.read(confessionsProvider).confessions.first;
      final initialCount = target.guessCount;
      final initialLen = container.read(confessionsProvider).confessions.length;

      for (final phoneGuess in <String>[
        '(987) 654-3210',
        '987.654.3210',
        '987–654–3210',
        '9876543210ok',
      ]) {
        expect(
          await notifier.submitGuess(
            confessionId: target.id,
            rawGuess: phoneGuess,
          ),
          'Phone numbers are blocked for privacy.',
        );
      }

      for (final rollGuess in <String>[
        'Roll No. 22104',
        '2211001',
        '22CSB0A12345',
      ]) {
        expect(
          await notifier.submitGuess(
            confessionId: target.id,
            rawGuess: rollGuess,
          ),
          'Student roll IDs are blocked for privacy.',
        );
      }

      expect(
        container.read(confessionsProvider).confessions.first.guessCount,
        initialCount,
      );

      expect(
        await notifier.publishConfession(
          body: 'Met near library',
          hostel: '9876543210',
          firstLetter: 'A',
          branch: 'CSE',
        ),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        await notifier.publishConfession(
          body: 'Met near library',
          hostel: 'LH-B',
          firstLetter: 'A',
          branch: '22CSB0A12',
        ),
        'Student roll IDs are blocked for privacy.',
      );
      expect(
        await notifier.publishConfession(
          body: 'Met near library',
          hostel: 'Roll No. 22104',
          firstLetter: 'A',
          branch: 'CSE',
        ),
        'Student roll IDs are blocked for privacy.',
      );
      expect(
        container.read(confessionsProvider).confessions.length,
        initialLen,
      );
    });
  });
}
