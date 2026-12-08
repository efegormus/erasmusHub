import 'package:provider/provider.dart';
import 'package:erasmus_hub/app.dart';
import 'package:erasmus_hub/services/preferences_service.dart';

import 'dart:async';

import 'package:erasmus_hub/providers/settings_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_preferences.dart';
import 'support/pump_app.dart';

import 'package:erasmus_hub/services/repositories/auth_repository.dart';

class DelayedPreferences extends FakePreferencesService {
  final loaded = Completer<ThemeMode>();
  @override
  Future<ThemeMode> readThemeMode() => loaded.future;
}

void main() {
  testWidgets('Settings and country consumers share the injected preferences', (
    tester,
  ) async {
    final preferences = FakePreferencesService();
    await pumpApp(tester, preferencesService: preferences);
    final context = tester.element(find.byType(ErasmusHubApp));
    expect(context.read<PreferencesService>(), same(preferences));
    await context.read<PreferencesService>().writeHomeCountry('Netherlands');
    await context.read<SettingsProvider>().setThemeMode(ThemeMode.dark);
    expect(preferences.mode, ThemeMode.dark);
    expect(
      await context.read<PreferencesService>().readHomeCountry(),
      'Netherlands',
    );
  });

  test(
    'Restores saved mode, persists changes across provider recreation',
    () async {
      final storage = FakePreferencesService()..mode = ThemeMode.dark;
      final first = SettingsProvider(storage);
      await first.ready;
      expect(first.themeMode, ThemeMode.dark);
      expect(await first.setThemeMode(ThemeMode.light), isTrue);
      first.dispose();
      final second = SettingsProvider(storage);
      await second.ready;
      expect(second.themeMode, ThemeMode.light);
      second.dispose();
    },
  );

  test(
    'Read/write failure is recoverable and does not change the active mode',
    () async {
      final storage = FakePreferencesService()..error = StateError('disk');
      final settings = SettingsProvider(storage);
      await settings.ready;
      expect(settings.themeMode, ThemeMode.system);
      expect(settings.error, isNotNull);
      expect(await settings.setThemeMode(ThemeMode.dark), isFalse);
      expect(settings.themeMode, ThemeMode.system);
      storage.error = null;
      expect(await settings.setThemeMode(ThemeMode.dark), isTrue);
      expect(settings.error, isNull);
      settings.dispose();
    },
  );

  test(
    'Loading prevents racing writes and safely finishes after disposal',
    () async {
      final storage = DelayedPreferences();
      final settings = SettingsProvider(storage);
      expect(await settings.setThemeMode(ThemeMode.dark), isFalse);
      settings.dispose();
      storage.loaded.complete(ThemeMode.light);
      await settings.ready;
    },
  );

  testWidgets('Profile switch changes the app theme and survives a fresh app', (
    tester,
  ) async {
    final storage = FakePreferencesService();
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'u1',
        email: 'student@mit.edu',
        emailVerified: true,
      ),
    );
    addTearDown(auth.dispose);
    await pumpApp(
      tester,
      path: '/profile',
      authRepository: auth,
      preferencesService: storage,
    );
    await tester.ensureVisible(find.text('Dark mode'));
    await tester.tap(find.text('Dark mode'));
    await tester.pumpAndSettle();
    expect(storage.mode, ThemeMode.dark);
    expect(
      Theme.of(tester.element(find.text('Dark mode'))).brightness,
      Brightness.dark,
    );
    await pumpApp(
      tester,
      path: '/profile',
      authRepository: auth,
      preferencesService: storage,
    );
    expect(
      Theme.of(tester.element(find.text('Dark mode'))).brightness,
      Brightness.dark,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dark profile fits small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(
      tester,
      path: '/profile',
      preferencesService: FakePreferencesService()..mode = ThemeMode.dark,
    );
    expect(tester.takeException(), isNull);
  });
}
