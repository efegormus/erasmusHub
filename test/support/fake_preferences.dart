import 'package:flutter/material.dart';
import 'package:erasmus_hub/services/preferences_service.dart';

class FakePreferencesService implements PreferencesService {
  ThemeMode mode = ThemeMode.system;
  Object? error;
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
