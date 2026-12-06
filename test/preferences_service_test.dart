import 'package:erasmus_hub/services/preferences_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};
  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test(
    'Missing/unknown theme uses system; all modes survive service recreation',
    () async {
      final storage = MemoryPreferences();
      final service = PreferencesService(storage);
      expect(await service.readThemeMode(), ThemeMode.system);
      storage.values[PreferencesService.themeModeKey] = 'unsupported';
      expect(await service.readThemeMode(), ThemeMode.system);
      for (final mode in ThemeMode.values) {
        await service.writeThemeMode(mode);
        expect(
          await PreferencesService(storage).readThemeMode(),
          mode,
        );
      }
    },
  );
}
