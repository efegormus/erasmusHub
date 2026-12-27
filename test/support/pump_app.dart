import 'fake_connectivity_service.dart';

import 'package:erasmus_hub/services/connectivity_service.dart';

import '../fixtures/student_data.dart';

import 'package:erasmus_hub/app.dart';

import '../fixtures/posts_data.dart';

import 'package:erasmus_hub/core/router/app_router.dart';
import 'package:erasmus_hub/providers/app_providers.dart';
import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:erasmus_hub/services/repositories/match_repository.dart';
import 'package:erasmus_hub/services/repositories/place_repository.dart';
import 'package:erasmus_hub/services/repositories/post_repository.dart';
import 'package:erasmus_hub/services/repositories/profile_repository.dart';
import 'package:erasmus_hub/services/repositories/university_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'fake_backend.dart';
import 'fake_preferences.dart';

import 'package:erasmus_hub/services/link_launcher.dart';
import 'package:erasmus_hub/services/preferences_service.dart';

import 'fake_place_repository.dart';
import 'fake_post_repository.dart';
import 'fake_university_repository.dart';

import 'package:provider/provider.dart';
import 'package:erasmus_hub/providers/session_provider.dart';

/// Mounts the real provider/router tree without Firebase initialization or I/O.
/// Owns the router (including a supplied one) and the default fake repository.
/// Callers own/dispose any custom repository they supply.
Future<GoRouter> pumpApp(
  WidgetTester tester, {
  String path = '/login',
  GoRouter? router,
  ConnectivityService? connectivityService,
  AuthRepository? authRepository,
  ProfileRepository? profileRepository,
  UniversityRepository? universityRepository,
  PostRepository? postRepository,
  PlaceRepository? placeRepository,
  MatchRepository? matchRepository,
  FirebaseServices? services,
  bool settle = true,
  PreferencesService? preferencesService,
  LinkLauncher? linkLauncher,
}) async {
  late GoRouter appRouter;
  // Screen tests start authenticated on protected paths; guard tests pass an
  // explicit signed-out fake. Public/auth screens retain signed-out defaults.
  final ownedRepository = authRepository == null
      ? FakeAuthRepository(
          initialSession: publicAppPaths.contains(Uri.parse(path).path)
              ? null
              : const AuthSession(
                  uid: 'test-user',
                  email: 'student@mit.edu',
                  emailVerified: true,
                ),
        )
      : null;
  addTearDown(() async {
    // Dispose SessionProvider's subscription before closing its event stream.
    await tester.pumpWidget(const SizedBox.shrink());
    appRouter.dispose();
    await ownedRepository?.dispose();
  });
  await tester.pumpWidget(
    AppProviders(
      key: UniqueKey(),
      connectivityService: connectivityService ?? FakeConnectivityService(),
      // Matches lists the placeholder students unless a test supplies its own.
      matchStudents: matchRepository == null ? kPlaceholderStudents : null,
      matchRepository: matchRepository,
      preferencesService: preferencesService ?? FakePreferencesService(),
      linkLauncher: linkLauncher ?? FakeLinkLauncher(),
      services: services ?? fakeServices(),
      authRepository: authRepository ?? ownedRepository!,
      // Never let a signed-in test session reach the fake Firestore client.
      profileRepository: profileRepository ?? FakeProfileRepository(),
      // Home lists the placeholder universities unless a test supplies its own.
      universityRepository:
          universityRepository ?? FakeUniversityRepository.withPlaceholders(),
      // Never let a test reach the fake Firestore client for posts either.
      postRepository: postRepository ?? FakePostRepository(placeholderPosts),
      // Places start with the seed data; one Delft place is the test user's.
      placeRepository: placeRepository ?? FakePlaceRepository.withSeed(),
      child: Builder(
        builder: (context) {
          appRouter =
              router ??
              createAppRouter(
                initialLocation: path,
                session: context.read<SessionProvider>(),
              );
          return ErasmusHubApp(router: appRouter);
        },
      ),
    ),
  );
  if (settle) await tester.pumpAndSettle();
  return appRouter;
}
