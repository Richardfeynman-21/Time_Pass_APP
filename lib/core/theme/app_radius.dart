import 'package:material_ui/material_ui.dart';

/// Border radius tokens and helpers extracted from the Stitch design system.
abstract final class AppRadius {
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double input = 16.0;
  static const double card = 20.0;
  static const double cardLarge = 22.0;
  static const double cardXl = 24.0;
  static const double pill = 28.0;
  static const double full = 999.0;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius inputAll = BorderRadius.all(Radius.circular(input));
  static const BorderRadius cardAll = BorderRadius.all(Radius.circular(card));
  static const BorderRadius cardLargeAll =
      BorderRadius.all(Radius.circular(cardLarge));
  static const BorderRadius cardXlAll = BorderRadius.all(Radius.circular(cardXl));
  static const BorderRadius pillAll = BorderRadius.all(Radius.circular(pill));
  static const BorderRadius fullAll = BorderRadius.all(Radius.circular(full));
}
