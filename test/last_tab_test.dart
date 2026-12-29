import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_preferences.dart';
import 'support/pump_app.dart';

void main() {
  int selectedTab(WidgetTester tester) =>
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(NavigationDestination, label));
    await tester.pumpAndSettle();
  }

  testWidgets('The app opens on the tab that was used last', (tester) async {
    final preferences = FakePreferencesService();
    await pumpApp(tester, path: '/', preferencesService: preferences);
    expect(selectedTab(tester), 0);
    await openTab(tester, 'Matches');
    expect(preferences.lastTab, 2);

    // A new app with the same storage, like closing and opening it again.
    final router = await pumpApp(
      tester,
      path: '/',
      preferencesService: preferences,
    );
    expect(selectedTab(tester), 2);
    expect(router.state.uri.path, '/matches');

    await openTab(tester, 'Home');
    expect(preferences.lastTab, 0);
  });

  testWidgets('A link to a page is not replaced by the saved tab', (
    tester,
  ) async {
    final router = await pumpApp(
      tester,
      path: '/universities/tu-delft',
      preferencesService: FakePreferencesService()..lastTab = 3,
    );
    expect(router.state.uri.path, '/universities/tu-delft');
  });

  testWidgets('Go to Home stays on Home after the tab was restored', (
    tester,
  ) async {
    final router = await pumpApp(
      tester,
      path: '/',
      preferencesService: FakePreferencesService()..lastTab = 1,
    );
    expect(selectedTab(tester), 1);
    router.go('/no-such-page');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go to Home'));
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 0);
  });

  testWidgets(
    'Preferences that cannot be read or saved leave the tabs usable',
    (tester) async {
      await pumpApp(
        tester,
        path: '/',
        preferencesService: FakePreferencesService()
          ..error = StateError('disk'),
      );
      expect(selectedTab(tester), 0);
      await openTab(tester, 'Profile');
      expect(selectedTab(tester), 3);
    },
  );

  testWidgets('Logging in after a logout starts on Home', (tester) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'test-user',
        email: 'student@mit.edu',
        emailVerified: true,
      ),
    );
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      path: '/',
      authRepository: auth,
      preferencesService: FakePreferencesService(),
    );
    await openTab(tester, 'Profile');
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/login');
    await auth.signIn(email: 'other@mit.edu', password: 'password1');
    router.go('/');
    await tester.pumpAndSettle();
    expect(selectedTab(tester), 0);
  });
}
