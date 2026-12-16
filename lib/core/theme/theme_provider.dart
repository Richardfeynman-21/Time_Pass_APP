import 'dart:async' show unawaited;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../session/session_provider.dart';

/// Riverpod [Notifier] managing the active [ThemeMode] for Trashly with
/// `shared_preferences` persistence.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _themePrefKey = 'trashly_theme_mode_v1';

  @override
  ThemeMode build() {
    final prefs = ref.read(sharedPreferencesProvider);
    final stored = prefs?.getString(_themePrefKey);
    return switch (stored) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      'system' || _ => ThemeMode.system,
    };
  }

  void setThemeMode(ThemeMode mode) {
    state = mode;
    final prefs = ref.read(sharedPreferencesProvider);
    if (prefs != null) {
      if (mode == ThemeMode.system) {
        unawaited(prefs.remove(_themePrefKey));
      } else {
        unawaited(prefs.setString(_themePrefKey, mode.name));
      }
    }
  }

  void toggle([Brightness? platformBrightness]) {
    final effective = state == ThemeMode.system
        ? (platformBrightness == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light)
        : state;
    final next = effective == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    setThemeMode(next);
  }
}

/// Global provider controlling Light (`TrashlyEditorialLight`) vs Dark (`TrashlyObsidianDark`).
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
