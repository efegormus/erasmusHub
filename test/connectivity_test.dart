import 'package:erasmus_hub/providers/connectivity_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/fake_connectivity_service.dart';
import 'support/pump_app.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Changes and resume refresh the provider without duplicate notifications',
    () async {
      final service = FakeConnectivityService();
      final provider = ConnectivityProvider(service);
      addTearDown(service.dispose);
      addTearDown(provider.dispose);
      final states = <bool>[];
      provider.addListener(() => states.add(provider.isOnline));
      service.setOnline(false);
      service.setOnline(false);
      await Future<void>.delayed(Duration.zero);
      expect(provider.isOnline, isFalse);
      service.online = true;
      provider.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);
      expect(states, [false, true]);
    },
  );

  testWidgets('Only the banner consumes the status bar inset while offline', (
    tester,
  ) async {
    tester.view.padding = const FakeViewPadding(top: 72);
    addTearDown(tester.view.resetPadding);
    final service = FakeConnectivityService();
    addTearDown(service.dispose);
    await pumpApp(tester, path: '/', connectivityService: service);
    final shell = find.byType(StatefulNavigationShell);
    double topInset() => MediaQuery.paddingOf(tester.element(shell)).top;
    final original = topInset();
    expect(original, greaterThan(0));

    service.setOnline(false);
    await tester.pumpAndSettle();
    expect(topInset(), 0);
    final banner = find.text('You are offline. Data may be out of date.');
    final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
      find
          .ancestor(
            of: banner,
            matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
          )
          .first,
    );
    final color = Theme.of(tester.element(banner)).colorScheme.errorContainer;
    expect(
      region.value.statusBarIconBrightness,
      ThemeData.estimateBrightnessForColor(color) == Brightness.light
          ? Brightness.dark
          : Brightness.light,
    );

    service.setOnline(true);
    await tester.pumpAndSettle();
    expect(topInset(), original);
  });

  testWidgets('Offline warning follows all tabs and disappears on reconnect', (
    tester,
  ) async {
    final service = FakeConnectivityService(online: false);
    addTearDown(service.dispose);
    await pumpApp(tester, path: '/', connectivityService: service);
    final banner = find.text('You are offline. Data may be out of date.');
    expect(banner, findsOneWidget);
    for (final tab in ['Places', 'Matches', 'Profile', 'Home']) {
      await tester.tap(find.text(tab).last);
      await tester.pumpAndSettle();
      expect(banner, findsOneWidget);
    }
    service.setOnline(true);
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
    expect(find.text('Find your destination'), findsOneWidget);
  });
}
