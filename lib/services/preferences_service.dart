import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device-local UI preferences; never stores account credentials.
class PreferencesService {
  PreferencesService([this._storage]);
  final SharedPreferencesAsync? _storage;
  SharedPreferencesAsync get _preferences =>
      _storage ?? SharedPreferencesAsync();

  static const themeModeKey = 'theme_mode';

  Future<ThemeMode> readThemeMode() async {
    final value = await _preferences.getString(themeModeKey);
    return ThemeMode.values.firstWhere(
      (mode) => mode.name == value,
      orElse: () => ThemeMode.system,
    );
  }

  Future<void> writeThemeMode(ThemeMode mode) =>
      _preferences.setString(themeModeKey, mode.name);
}
