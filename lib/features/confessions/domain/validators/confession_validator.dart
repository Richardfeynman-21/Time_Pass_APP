/// Pure validation and anti-doxx sanitization rules for Guess Who confessions.
abstract final class ConfessionValidator {
  static final RegExp _phonePattern = RegExp(
    r'\d{8,}|(?:\+\s*)?(?:\(\s*\+?\d+\s*\)|\d+)(?:[\s.\-_/\u2013\u2014]+(?:\(\s*\d+\s*\)|\d+)|\(\s*\d+\s*\))+',
  );

  static final RegExp _rollPattern = RegExp(
    r'\b(?:\d{2}\s*[A-Za-z]{2,4}\s*(?=[A-Za-z0-9]*\d)[A-Za-z0-9]{2,12}|[A-Za-z]\s*\d{2}\s*[A-Za-z]{2,4}\s*\d{2,6}|[A-Za-z]{2,4}\s*\d{2}\s*[A-Za-z]?\s*\d{3,6})\b|(?<![.\d])\d{7}(?!\d)',
  );

  static final RegExp _explicitRollPrefixPattern = RegExp(
    r'\broll\s*(?:no\.?|num\.?|number|id)?\s*[:#-]?\s*(?=[A-Za-z0-9]*\d)[A-Za-z0-9]{3,}\b',
    caseSensitive: false,
  );

  static final RegExp _asciiLetterPattern = RegExp(r'[A-Za-z]');

  /// Validates the main anonymous confession body.
  static String? validateBody(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return 'Please write a confession before publishing.';
    }
    if (_containsPhoneNumber(text)) {
      return 'Phone numbers are blocked for privacy.';
    }
    if (_containsRollId(text)) {
      return 'Student roll IDs are blocked for privacy.';
    }
    return null;
  }

  /// Validates an inline anonymous guess submission.
  static String? validateGuess(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return 'Enter a guess before sending.';
    }
    if (_containsPhoneNumber(text)) {
      return 'Phone numbers are blocked for privacy.';
    }
    if (_containsRollId(text)) {
      return 'Student roll IDs are blocked for privacy.';
    }
    return null;
  }

  /// Extracts and uppercases the first alphabetic character, or returns empty.
  static String clampFirstLetter(String raw) {
    final match = _asciiLetterPattern.firstMatch(raw.trim());
    if (match == null) {
      return '';
    }
    return match.group(0)!.toUpperCase();
  }

  /// Validates a custom clue field against privacy rules.
  static String? validateClue(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return 'Enter a clue or remove empty row.';
    }
    if (_containsPhoneNumber(text)) {
      return 'Phone numbers are blocked for privacy.';
    }
    if (_containsRollId(text)) {
      return 'Student roll IDs are blocked for privacy.';
    }
    return null;
  }

  /// Validates the single-letter first-name clue field.
  static String? validateFirstLetter(String raw) {
    if (clampFirstLetter(raw).length != 1) {
      return 'Enter 1 letter';
    }
    return null;
  }

  /// Validates the academic branch clue field.
  static String? validateBranch(String raw) {
    final text = raw.trim();
    if (text.isEmpty) {
      return 'Enter branch';
    }
    if (_containsPhoneNumber(text)) {
      return 'Phone numbers are blocked for privacy.';
    }
    if (_containsRollId(text)) {
      return 'Student roll IDs are blocked for privacy.';
    }
    return null;
  }

  static bool _containsPhoneNumber(String text) {
    for (final match in _phonePattern.allMatches(text)) {
      final candidate = match.group(0) ?? '';
      final digitCount = candidate.replaceAll(RegExp(r'\D'), '').length;
      if (digitCount >= 8) {
        return true;
      }
    }
    return false;
  }

  static bool _containsRollId(String text) {
    return _rollPattern.hasMatch(text) ||
        _explicitRollPrefixPattern.hasMatch(text);
  }
}
