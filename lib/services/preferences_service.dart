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
  static const placesCityKey = 'places_city';
  static const placesCategoryKey = 'places_category';
  static const lastTabKey = 'last_tab';

  /// Home, Places, Matches and Profile.
  static const tabCount = 4;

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

  /// Last city picked on Places. Null when nothing was saved yet.
  Future<String?> readPlacesCity() async {
    final value = (await _preferences.getString(placesCityKey))?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> writePlacesCity(String city) =>
      _preferences.setString(placesCityKey, city.trim());

  /// Category chip name on Places (e.g. "cafe"). Null represents All.
  Future<String?> readPlacesCategory() async {
    final value = (await _preferences.getString(placesCategoryKey))?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  Future<void> writePlacesCategory(String? category) async {
    if (category == null || category.isEmpty) {
      await _preferences.remove(placesCategoryKey);
    } else {
      await _preferences.setString(placesCategoryKey, category);
    }
  }

  /// Index of the tab that was open last. Anything that is not the index of
  /// a real tab (missing, not a number, negative, too large) means Home.
  Future<int> readLastTab() async {
    final value = await _preferences.getString(lastTabKey);
    final index = int.tryParse(value ?? '') ?? 0;
    return index >= 0 && index < tabCount ? index : 0;
  }

  Future<void> writeLastTab(int index) =>
      _preferences.setString(lastTabKey, '$index');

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
