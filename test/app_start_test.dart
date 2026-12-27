import 'support/fake_connectivity_service.dart';

import 'package:erasmus_hub/app.dart';

import 'fixtures/posts_data.dart';

import 'package:erasmus_hub/providers/app_providers.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/fake_post_repository.dart';
import 'support/fake_preferences.dart';
import 'support/fake_university_repository.dart';

/// Starts the real app (it owns its router) with fake repositories, the way
/// it opens on a phone, with no deep link.
Future<void> _startApp(WidgetTester tester, FakeAuthRepository auth) async {
  addTearDown(() async {
    // Dispose SessionProvider's subscription before closing its event stream.
    await tester.pumpWidget(const SizedBox.shrink());
    await auth.dispose();
  });
  await tester.pumpWidget(
    AppProviders(
      key: UniqueKey(),
      connectivityService: FakeConnectivityService(),
      preferencesService: FakePreferencesService(),
      services: fakeServices(),
      authRepository: auth,
      profileRepository: FakeProfileRepository(),
      universityRepository: FakeUniversityRepository.withPlaceholders(),
      postRepository: FakePostRepository(placeholderPosts),
      child: const ErasmusHubApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('A signed-in student opens straight on Home', (tester) async {
    await _startApp(
      tester,
      FakeAuthRepository(
        initialSession: const AuthSession(
          uid: 'student',
          email: 'student@sabanciuniv.edu',
          emailVerified: true,
        ),
      ),
    );
    expect(find.text('Find your destination'), findsOneWidget);
    expect(find.text('Log in'), findsNothing);
  });

  testWidgets('A signed-out student opens on the login screen', (tester) async {
    await _startApp(tester, FakeAuthRepository());
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Find your destination'), findsNothing);
  });
}
