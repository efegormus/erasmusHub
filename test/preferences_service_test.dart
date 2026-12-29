import 'package:erasmus_hub/services/preferences_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MemoryPreferences extends Fake implements SharedPreferencesAsync {
  final values = <String, String>{};
  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }

  @override
  Future<String?> getString(String key) async => values[key];
  @override
  Future<void> setString(String key, String value) async {
    values[key] = value;
  }
}

void main() {
  test(
    'Country survives recreation; clearing it leaves theme untouched',
    () async {
      final storage = MemoryPreferences();
      final service = PreferencesService(storage);
      expect(await service.readHomeCountry(), isNull);
      await service.writeThemeMode(ThemeMode.dark);
      await service.writeHomeCountry('  Netherlands  ');
      expect(
        await PreferencesService(storage).readHomeCountry(),
        'Netherlands',
      );
      await service.writeHomeCountry(null);
      expect(
        storage.values.containsKey(PreferencesService.homeCountryKey),
        isFalse,
      );
      await service.writeHomeCountry('France');
      await service.writeHomeCountry(' ');
      expect(await service.readHomeCountry(), isNull);
      expect(await service.readThemeMode(), ThemeMode.dark);
    },
  );

  test('The last tab survives service recreation', () async {
    final storage = MemoryPreferences();
    expect(await PreferencesService(storage).readLastTab(), 0);
    for (var tab = 0; tab < PreferencesService.tabCount; tab++) {
      await PreferencesService(storage).writeLastTab(tab);
      expect(await PreferencesService(storage).readLastTab(), tab);
    }
  });

  test('A saved tab that does not exist falls back to Home', () async {
    final storage = MemoryPreferences();
    final service = PreferencesService(storage);
    for (final broken in ['-1', '4', '99', 'places', '1.5', '']) {
      storage.values[PreferencesService.lastTabKey] = broken;
      expect(await service.readLastTab(), 0, reason: '"$broken"');
    }
  });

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
        expect(await PreferencesService(storage).readThemeMode(), mode);
      }
    },
  );
}
