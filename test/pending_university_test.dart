import 'package:erasmus_hub/core/router/app_routes.dart';
import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/profile_data.dart';
import 'support/fake_backend.dart';
import 'support/fake_university_repository.dart';
import 'support/pump_app.dart';

/// Opens the signed-in student's profile. Their home university is in the
/// list, either approved or still waiting.
Future<void> _openProfile(WidgetTester tester, {required bool approved}) async {
  final auth = FakeAuthRepository(
    initialSession: AuthSession(
      uid: kCurrentUser.id,
      email: kCurrentUser.email,
      emailVerified: true,
    ),
  );
  addTearDown(auth.dispose);
  final profiles = FakeProfileRepository();
  addTearDown(profiles.dispose);
  await pumpApp(
    tester,
    path: AppRoutes.profile,
    authRepository: auth,
    profileRepository: profiles,
    universityRepository: FakeUniversityRepository([
      University(
        id: 'home',
        name: kCurrentUser.homeUniversity,
        city: 'Istanbul',
        country: 'Turkey',
        approved: approved,
        createdBy: kCurrentUser.id,
      ),
    ]),
  );
}

void main() {
  testWidgets('Profile says when the home university waits for approval', (
    tester,
  ) async {
    await _openProfile(tester, approved: false);
    expect(find.text(kCurrentUser.homeUniversity), findsOneWidget);
    expect(find.text('Waiting for approval'), findsOneWidget);
  });

  testWidgets('The note is gone once the university is approved', (
    tester,
  ) async {
    await _openProfile(tester, approved: true);
    expect(find.text(kCurrentUser.homeUniversity), findsOneWidget);
    expect(find.text('Waiting for approval'), findsNothing);
  });
}
