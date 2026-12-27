import 'package:erasmus_hub/providers/connectivity_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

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
