import 'package:erasmus_hub/app.dart';
import 'package:erasmus_hub/core/router/app_router.dart';
import 'package:erasmus_hub/providers/app_providers.dart';
import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:erasmus_hub/services/repositories/profile_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'fake_backend.dart';
import 'fake_preferences.dart';

import 'package:erasmus_hub/services/preferences_service.dart';

/// Mounts the real provider/router tree without Firebase initialization or I/O.
/// Owns the router (including a supplied one) and the default fake repository.
/// Callers own/dispose any custom repository they supply.
Future<GoRouter> pumpApp(
  WidgetTester tester, {
  String path = '/login',
  GoRouter? router,
  AuthRepository? authRepository,
  ProfileRepository? profileRepository,
  FirebaseServices? services,
  bool settle = true,
  PreferencesService? preferencesService,
}) async {
  final appRouter = router ?? createAppRouter(initialLocation: path);
  final ownedRepository = authRepository == null ? FakeAuthRepository() : null;
  addTearDown(() async {
    // Dispose SessionProvider's subscription before closing its event stream.
    await tester.pumpWidget(const SizedBox.shrink());
    appRouter.dispose();
    await ownedRepository?.dispose();
  });
  await tester.pumpWidget(
    AppProviders(
      key: UniqueKey(),
      preferencesService: preferencesService ?? FakePreferencesService(),
      services: services ?? fakeServices(),
      authRepository: authRepository ?? ownedRepository!,
      // Never let a signed-in test session reach the fake Firestore client.
      profileRepository: profileRepository ?? FakeProfileRepository(),
      child: ErasmusHubApp(router: appRouter),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return appRouter;
}
