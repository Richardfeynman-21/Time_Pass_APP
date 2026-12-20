import 'package:material_ui/material_ui.dart';

import '../theme/app_radius.dart';

/// Compact inline pill displaying a user's gender symbol and label beside their handle.
class TrashlyGenderTag extends StatelessWidget {
  const TrashlyGenderTag({
    super.key,
    required this.label,
    this.symbol,
    this.compact = false,
  });

  final String? label;
  final String? symbol;
  final bool compact;

  static const Set<String> _hiddenValues = <String>{
    '',
    'anonymous',
    'student',
    'unspecified',
    'not specified',
    'not verified yet',
    'not shared by google',
    'none',
    'unknown',
    'n/a',
  };

  /// Returns `true` when [rawLabel] represents a real, displayable gender value.
  static bool isDisplayable(String? rawLabel) {
    final normalized = (rawLabel ?? '').trim().toLowerCase();
    return !_hiddenValues.contains(normalized);
  }

  /// Resolves a normalized symbol (`♀`, `♂`, `⚧`) for [label].
  static String resolveSymbol(String? label, {String? explicitSymbol}) {
    final trimmedSymbol = (explicitSymbol ?? '').trim();
    if (trimmedSymbol.isNotEmpty) return trimmedSymbol;
    final lower = (label ?? '').trim().toLowerCase();
    if (lower == 'female' || lower == 'woman' || lower == 'f') return '♀';
    if (lower == 'male' || lower == 'man' || lower == 'm') return '♂';
    if (lower.contains('non') || lower.contains('other')) return '⚧';
    return '';
  }

  /// Formats `[symbol] [label]` for display.
  static String format(String? label, {String? explicitSymbol}) {
    if (!isDisplayable(label)) return '';
    final trimmedLabel = label!.trim();
    final resolved = resolveSymbol(trimmedLabel, explicitSymbol: explicitSymbol);
    if (resolved.isEmpty) return trimmedLabel;
    return '$resolved $trimmedLabel';
  }

  @override
  Widget build(BuildContext context) {
    final formatted = format(label, explicitSymbol: symbol);
    if (formatted.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final lower = label!.trim().toLowerCase();
    final isFemale =
        lower == 'female' || lower == 'woman' || lower == 'f';
    final isMale =
        lower == 'male' || lower == 'man' || lower == 'm';

    final Color bg;
    final Color border;
    final Color fg;

    if (isFemale) {
      bg = isDark
          ? const Color(0xFFEC4899).withValues(alpha: 0.16)
          : const Color(0xFFFCE7F3);
      border = isDark
          ? const Color(0xFFF472B6).withValues(alpha: 0.30)
          : const Color(0xFFF9A8D4);
      fg = isDark ? const Color(0xFFFCE7F3) : const Color(0xFF9D174D);
    } else if (isMale) {
      bg = isDark
          ? const Color(0xFF3B82F6).withValues(alpha: 0.18)
          : const Color(0xFFEFF6FF);
      border = isDark
          ? const Color(0xFF60A5FA).withValues(alpha: 0.32)
          : const Color(0xFFBFDBFE);
      fg = isDark ? const Color(0xFFDBEAFE) : const Color(0xFF1D4ED8);
    } else {
      bg = isDark
          ? Colors.white.withValues(alpha: 0.08)
          : const Color(0xFFF3F4F6);
      border = isDark
          ? Colors.white.withValues(alpha: 0.14)
          : const Color(0xFFE5E7EB);
      fg = isDark ? const Color(0xFFE5E7EB) : const Color(0xFF374151);
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 7,
        vertical: compact ? 1.5 : 2,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: AppRadius.fullAll,
        border: Border.all(color: border, width: 0.8),
      ),
      child: Text(
        formatted,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: compact ? 10.5 : 11,
          fontWeight: FontWeight.w600,
          height: 1.15,
          color: fg,
        ),
      ),
    );
  }
}
