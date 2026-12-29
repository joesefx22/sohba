import 'package:flutter/material.dart';

import 'package:sohba/core/data/local/local_prefs.dart';

/// Persists and exposes the active [ThemeMode] (`system`, `light`, or `dark`).
class ThemeProvider extends ChangeNotifier {
  ThemeProvider({ThemeMode initialMode = ThemeMode.system})
      : _themeMode = initialMode;

  static const String prefsKey = 'theme_mode';

  ThemeMode _themeMode;
  ThemeMode get themeMode => _themeMode;

  String get modeKey => serializeMode(_themeMode);

  /// Load persisted preference from [LocalPrefs].
  Future<void> load() async {
    final saved = await LocalPrefs.instance.getString(prefsKey);
    final parsed = parseMode(saved);
    if (parsed != _themeMode) {
      _themeMode = parsed;
      notifyListeners();
    }
  }

  /// Read initial mode before `runApp` to prevent any first-frame theme flash.
  static Future<ThemeMode> readInitialMode() async {
    try {
      final saved = await LocalPrefs.instance.getString(prefsKey);
      return parseMode(saved);
    } catch (_) {
      return ThemeMode.system;
    }
  }

  /// Switch mode immediately and persist to [LocalPrefs].
  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await LocalPrefs.instance.setString(prefsKey, serializeMode(mode));
  }

  static ThemeMode parseMode(String? raw) {
    switch (raw) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      case 'system':
      default:
        return ThemeMode.system;
    }
  }

  static String serializeMode(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }
}
