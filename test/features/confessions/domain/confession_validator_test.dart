import 'package:flutter_test/flutter_test.dart';
import 'package:trashly/features/confessions/domain/validators/confession_validator.dart';

void main() {
  group('ConfessionValidator.validateBody', () {
    test('rejects empty and whitespace-only confession bodies', () {
      expect(ConfessionValidator.validateBody(''), isNotNull);
      expect(ConfessionValidator.validateBody('   \n\t  '), isNotNull);
    });

    test('rejects 10-digit phone numbers and formatted phone runs', () {
      expect(
        ConfessionValidator.validateBody('Call me at 9876543210 tonight'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Ping +91 98765 43210 after lab'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Text 98765-43210 for notes'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Reach out on 12345678 soon'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Call (987) 654-3210 after class'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBody('Ping 987.654.3210 tonight'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBody('Text 987–654–3210 for notes'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBody('Text 987—654—3210 for notes'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBody('DM 9876543210ok fast'),
        'Phone numbers are blocked for privacy.',
      );
    });

    test('rejects campus roll IDs and explicit roll number prefixes', () {
      expect(
        ConfessionValidator.validateBody('Seen 21CSB0A12 near the library'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Ask B22EC045 about the notes'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Roll No: 211045 dropped a folder'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('roll id 22ee009 in seminar hall'),
        isNotNull,
      );
      expect(
        ConfessionValidator.validateBody('Ask Roll No. 22104 after lab'),
        'Student roll IDs are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBody('Check with 2211001 in hostel'),
        'Student roll IDs are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBody('Shoutout to 22CSB0A12345'),
        'Student roll IDs are blocked for privacy.',
      );
    });

    test('accepts valid anonymous confession text with normal campus numbers', () {
      expect(
        ConfessionValidator.validateBody(
          'To the person studying on the 2nd floor library corner near 1.8K hostel—your playlist is elite.',
        ),
        isNull,
      );
      expect(
        ConfessionValidator.validateBody(
          'Thanks for sharing lecture notes from the 2026 workshop!',
        ),
        isNull,
      );
      expect(
        ConfessionValidator.validateBody(
          'Met #204 near LH-B during 2nd year CSE seminar for 24hours hackathon.',
        ),
        isNull,
      );
      expect(
        ConfessionValidator.validateBody(
          'Cinnamon roll from the night canteen was great.',
        ),
        isNull,
      );
    });
  });

  group('ConfessionValidator.validateGuess', () {
    test('rejects empty guesses and doxxing inputs', () {
      expect(ConfessionValidator.validateGuess(''), isNotNull);
      expect(ConfessionValidator.validateGuess('   '), isNotNull);
      expect(ConfessionValidator.validateGuess('9876543210'), isNotNull);
      expect(ConfessionValidator.validateGuess('(987) 654-3210'), isNotNull);
      expect(ConfessionValidator.validateGuess('987.654.3210'), isNotNull);
      expect(ConfessionValidator.validateGuess('987–654–3210'), isNotNull);
      expect(ConfessionValidator.validateGuess('9876543210ok'), isNotNull);
      expect(ConfessionValidator.validateGuess('21CSB0A12'), isNotNull);
      expect(ConfessionValidator.validateGuess('Roll No. 22104'), isNotNull);
      expect(ConfessionValidator.validateGuess('2211001'), isNotNull);
      expect(ConfessionValidator.validateGuess('22CSB0A12345'), isNotNull);
    });

    test('accepts valid handle or clue guesses', () {
      expect(ConfessionValidator.validateGuess('@aarav_k?'), isNull);
      expect(
        ConfessionValidator.validateGuess('2nd year CSE from 1.8K'),
        isNull,
      );
    });
  });

  group('ConfessionValidator.clampFirstLetter', () {
    test('clamps to a single uppercase alphabetic character', () {
      expect(ConfessionValidator.clampFirstLetter('arjun'), 'A');
      expect(ConfessionValidator.clampFirstLetter(' s '), 'S');
      expect(ConfessionValidator.clampFirstLetter('Z'), 'Z');
      expect(ConfessionValidator.clampFirstLetter('123b'), 'B');
      expect(ConfessionValidator.clampFirstLetter('123!'), '');
      expect(ConfessionValidator.clampFirstLetter(''), '');
    });
  });

  group('ConfessionValidator clue field validators', () {
    test('validates hostel, first letter, and branch', () {
      expect(ConfessionValidator.validateHostel(''), isNotNull);
      expect(ConfessionValidator.validateHostel('1.8K'), isNull);
      expect(ConfessionValidator.validateHostel('LH-B'), isNull);
      expect(
        ConfessionValidator.validateHostel('(987) 654-3210'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateHostel('9876543210ok'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateHostel('2211001'),
        'Student roll IDs are blocked for privacy.',
      );

      expect(ConfessionValidator.validateFirstLetter(''), isNotNull);
      expect(ConfessionValidator.validateFirstLetter('9'), isNotNull);
      expect(ConfessionValidator.validateFirstLetter('a'), isNull);

      expect(ConfessionValidator.validateBranch('  '), isNotNull);
      expect(ConfessionValidator.validateBranch('CSE'), isNull);
      expect(ConfessionValidator.validateBranch('2nd year'), isNull);
      expect(
        ConfessionValidator.validateBranch('987.654.3210'),
        'Phone numbers are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBranch('22CSB0A12345'),
        'Student roll IDs are blocked for privacy.',
      );
      expect(
        ConfessionValidator.validateBranch('Roll No. 22104'),
        'Student roll IDs are blocked for privacy.',
      );
    });
  });
}
