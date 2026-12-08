import 'package:flutter/material.dart';
import 'package:erasmus_hub/services/preferences_service.dart';

class FakePreferencesService implements PreferencesService {
  ThemeMode mode = ThemeMode.system;
  Object? error;
  String? homeCountry;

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
