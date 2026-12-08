import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Device-local UI preferences; never stores account credentials.
class PreferencesService {
  PreferencesService([this._storage]);
  final SharedPreferencesAsync? _storage;
  SharedPreferencesAsync get _preferences =>
      _storage ?? SharedPreferencesAsync();

  static const themeModeKey = 'theme_mode';
  static const homeCountryKey = 'home_country';

  /// Null represents the All countries filter.
  Future<String?> readHomeCountry() async {
    final value = (await _preferences.getString(homeCountryKey))?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> writeHomeCountry(String? country) async {
    final value = country?.trim();
    if (value == null || value.isEmpty) {
      await _preferences.remove(homeCountryKey);
    } else {
      await _preferences.setString(homeCountryKey, value);
    }
  }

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
