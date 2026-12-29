import 'package:flutter/material.dart';
import 'package:erasmus_hub/services/preferences_service.dart';

class FakePreferencesService implements PreferencesService {
  ThemeMode mode = ThemeMode.system;
  Object? error;
  String? homeCountry;
  String? placesCity;
  String? placesCategory;
  int lastTab = 0;

  @override
  Future<int> readLastTab() async {
    if (error != null) throw error!;
    return lastTab;
  }

  @override
  Future<void> writeLastTab(int index) async {
    if (error != null) throw error!;
    lastTab = index;
  }

  @override
  Future<String?> readPlacesCity() async {
    if (error != null) throw error!;
    return placesCity;
  }

  @override
  Future<void> writePlacesCity(String city) async {
    if (error != null) throw error!;
    placesCity = city;
  }

  @override
  Future<String?> readPlacesCategory() async {
    if (error != null) throw error!;
    return placesCategory;
  }

  @override
  Future<void> writePlacesCategory(String? category) async {
    if (error != null) throw error!;
    placesCategory = category;
  }

  @override
  Future<String?> readHomeCountry() async {
    if (error != null) throw error!;
    return homeCountry;
  }

  @override
  Future<void> writeHomeCountry(String? country) async {
    if (error != null) throw error!;
    final value = country?.trim();
    homeCountry = value == null || value.isEmpty ? null : value;
  }

  @override
  Future<ThemeMode> readThemeMode() async {
    if (error != null) throw error!;
    return mode;
  }

  @override
  Future<void> writeThemeMode(ThemeMode value) async {
    if (error != null) throw error!;
    mode = value;
  }
}
