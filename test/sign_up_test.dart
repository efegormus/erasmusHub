import 'package:erasmus_hub/core/router/app_routes.dart';
import 'package:erasmus_hub/models/university.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

import 'support/fake_backend.dart';
import 'support/fake_university_repository.dart';
import 'support/pump_app.dart';

const _email = 'student@sabanciuniv.edu';
const _password = 'password123';

/// The universities Firestore would hold for the home university list.
FakeUniversityRepository _universities() => FakeUniversityRepository(const [
  University(
    id: 'sabanci',
    name: 'Sabanci University',
    city: 'Istanbul',
    country: 'Turkey',
  ),
  University(
    id: 'leuven',
    name: 'KU Leuven',
    city: 'Leuven',
    country: 'Belgium',
  ),
  University(
    id: 'pending',
    name: 'Pending University',
    city: 'Istanbul',
    country: 'Turkey',
    approved: false,
    createdBy: 'someone-else',
  ),
]);

Future<GoRouter> _openSignUp(
  WidgetTester tester, {
  required FakeAuthRepository auth,
  required FakeProfileRepository profiles,
  FakeUniversityRepository? universities,
}) {
  addTearDown(auth.dispose);
  addTearDown(profiles.dispose);
  return pumpApp(
    tester,
    path: AppRoutes.signUpAccount,
    authRepository: auth,
    profileRepository: profiles,
    universityRepository: universities ?? _universities(),
  );
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Step 1: fills the account form and continues to the profile step.
Future<void> _completeAccountStep(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), _email);
  await tester.enterText(fields.at(1), _password);
  await tester.enterText(fields.at(2), _password);
  await _tap(tester, find.text('Continue'));
}

/// Types a prefix and picks the suggestion, like a student would.
Future<void> _pickUniversity(
  WidgetTester tester, {
  String prefix = 'Sab',
  String name = 'Sabanci University',
}) async {
  await tester.enterText(find.byType(TextFormField).at(1), prefix);
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

/// Opens Add university from step 2, fills it in and returns to the form.
Future<void> _addUniversity(WidgetTester tester, String name) async {
  await _tap(tester, find.text('+ University not listed? Add it'));
  await tester.enterText(find.byType(TextFormField).first, name);
  await _tap(tester, find.text('Select country'));
  await tester.enterText(find.byType(TextField).last, 'aust');
  await tester.pumpAndSettle();
  await tester.tap(find.text('Austria').last);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).last, 'Graz');
  await _tap(tester, find.widgetWithText(FilledButton, 'Add university'));
}

/// Step 2: a complete, valid profile (the Create account tap is left to the test).
Future<void> _fillProfileStep(WidgetTester tester) async {
  final fields = find.byType(TextFormField);
  await tester.enterText(fields.at(0), '  Ada Lovelace ');
  await tester.enterText(fields.at(2), 'Computer Science');
  await tester.enterText(fields.at(3), 'Economics');
  await _tap(tester, find.text('Returned'));
  await _tap(tester, find.byType(CheckboxListTile));
  await _pickUniversity(tester);
}

class _FirstMailFails extends FakeAuthRepository {
  @override
  Future<void> sendEmailVerification() async {
    if (!calls.contains('sendEmailVerification')) {
      calls.add('sendEmailVerification');
      throw StateError('offline');
    }
    await super.sendEmailVerification();
  }
}

void main() {
  testWidgets(
    'A failed first email allows immediate resend without another signup',
    (tester) async {
      final auth = _FirstMailFails();
      final profiles = FakeProfileRepository();
      await _openSignUp(tester, auth: auth, profiles: profiles);
      await _completeAccountStep(tester);
      await _fillProfileStep(tester);
      await _tap(tester, find.text('Create account'));
      expect(
        find.textContaining('Could not send the verification email'),
        findsOneWidget,
      );
      expect(find.text('Verification link sent to'), findsNothing);
      await _tap(tester, find.text('Resend link'));
      expect(find.text('Verification link sent to'), findsOneWidget);
      expect(auth.calls, [
        'signUp',
        'sendEmailVerification',
        'sendEmailVerification',
      ]);
      expect(profiles.saved, hasLength(1));
    },
  );

  testWidgets(
    'A pre-existing session cannot be reused to overwrite a profile',
    (tester) async {
      final auth = FakeAuthRepository();
      await auth.signIn(email: 'other@university.edu', password: _password);
      final profiles = FakeProfileRepository();
      await _openSignUp(tester, auth: auth, profiles: profiles);
      await _completeAccountStep(tester);
      await _fillProfileStep(tester);
      await _tap(tester, find.text('Create account'));
      expect(profiles.saved, isEmpty);
      expect(auth.calls, ['signIn']);
      expect(
        find.text('Log out before creating a new account.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Step 1 rejects a non-university email, a short password and '
      'a mismatch', (tester) async {
    final auth = FakeAuthRepository();
    final router = await _openSignUp(
      tester,
      auth: auth,
      profiles: FakeProfileRepository(),
    );
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'student@gmail.com');
    await tester.enterText(fields.at(1), 'short');
    await tester.enterText(fields.at(2), 'different');
    await _tap(tester, find.text('Continue'));
    expect(
      find.text('Please use your university email (.edu or .edu.tr).'),
      findsOneWidget,
    );
    expect(find.text('Enter at least 8 characters.'), findsOneWidget);
    expect(find.text('Passwords do not match.'), findsOneWidget);
    expect(router.state.uri.path, AppRoutes.signUpAccount);
    expect(auth.calls, isEmpty);
  });

  testWidgets('Step 1 sends nothing to Firebase and moves to step 2', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final router = await _openSignUp(
      tester,
      auth: auth,
      profiles: FakeProfileRepository(),
    );
    await _completeAccountStep(tester);
    expect(router.state.uri.path, AppRoutes.signUpProfile);
    expect(find.text('Step 2 of 2 · Profile'), findsOneWidget);
    expect(auth.calls, isEmpty);
  });

  testWidgets('Step 2 blocks empty fields and a missing KVKK consent', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final router = await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _tap(tester, find.text('Create account'));
    expect(find.text('This field is required.'), findsNWidgets(3));
    expect(find.text('You must accept to create an account.'), findsOneWidget);
    expect(router.state.uri.path, AppRoutes.signUpProfile);
    expect(auth.calls, isEmpty);
    expect(profiles.saved, isEmpty);
  });

  testWidgets('Step 2 limits the full name to 100 characters', (tester) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await tester.enterText(find.byType(TextFormField).first, 'A' * 101);
    await _tap(tester, find.text('Create account'));
    expect(find.text('Use at most 100 characters.'), findsOneWidget);
    expect(auth.calls, isEmpty);
    expect(profiles.saved, isEmpty);
  });

  testWidgets('Step 2 rejects a typed university that is not in the list', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Atlantis University',
    );
    await tester.pumpAndSettle();
    await _tap(tester, find.text('Create account'));
    expect(
      find.text('Pick a university from the list or add it below.'),
      findsOneWidget,
    );
    expect(auth.calls, isEmpty);
    expect(profiles.saved, isEmpty);
  });

  testWidgets('A university added at sign-up is sent for approval once the '
      'account exists', (tester) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final universities = _universities();
    final before = universities.universities.length;
    final router = await _openSignUp(
      tester,
      auth: auth,
      profiles: profiles,
      universities: universities,
    );
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _addUniversity(tester, '  University   of Graz ');
    expect(router.state.uri.path, AppRoutes.signUpProfile);
    // Nothing is saved before there is an account.
    expect(universities.universities, hasLength(before));
    expect(auth.calls, isEmpty);

    await _tap(tester, find.text('Create account'));
    expect(auth.calls, ['signUp', 'sendEmailVerification']);
    expect(profiles.saved.single.homeUniversity, 'University of Graz');
    final added = universities.universities.last;
    expect(added.name, 'University of Graz');
    expect(added.city, 'Graz');
    expect(added.country, 'Austria');
    expect(added.approved, isFalse);
    expect(added.createdBy, 'test-user');
    expect(router.state.uri.path, AppRoutes.verifyEmail);
  });

  testWidgets('Adding a university that is already listed selects it', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final universities = _universities();
    final before = universities.universities.length;
    await _openSignUp(
      tester,
      auth: auth,
      profiles: profiles,
      universities: universities,
    );
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _addUniversity(tester, 'ku leuven');
    await _tap(tester, find.text('Create account'));
    expect(profiles.saved.single.homeUniversity, 'KU Leuven');
    expect(universities.universities, hasLength(before));
  });

  testWidgets('A university that cannot be sent does not stop the sign-up', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final universities = _universities()..createError = StateError('offline');
    final router = await _openSignUp(
      tester,
      auth: auth,
      profiles: profiles,
      universities: universities,
    );
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _addUniversity(tester, 'University of Graz');
    await _tap(tester, find.text('Create account'));
    expect(
      find.textContaining('Your university could not be sent for approval.'),
      findsOneWidget,
    );
    expect(auth.calls, ['signUp', 'sendEmailVerification']);
    expect(profiles.saved.single.homeUniversity, 'University of Graz');
    expect(router.state.uri.path, AppRoutes.verifyEmail);
  });

  testWidgets('The home university list comes from Firestore, approved ones '
      'only', (tester) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await tester.enterText(find.byType(TextFormField).at(1), 'Pend');
    await tester.pumpAndSettle();
    expect(find.text('Pending University'), findsNothing);
    await _pickUniversity(tester, prefix: 'Leu', name: 'KU Leuven');
    await _tap(tester, find.text('Create account'));
    expect(profiles.saved.single.homeUniversity, 'KU Leuven');
  });

  testWidgets('The built-in list is used when the universities cannot be '
      'loaded', (tester) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final universities = _universities()..watchError = StateError('offline');
    await _openSignUp(
      tester,
      auth: auth,
      profiles: profiles,
      universities: universities,
    );
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _tap(tester, find.text('Create account'));
    expect(profiles.saved.single.homeUniversity, 'Sabanci University');
  });

  testWidgets('Creating the account signs up, saves the profile and opens '
      'Verify email', (tester) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository();
    final router = await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _tap(tester, find.text('Create account'));
    expect(auth.calls, ['signUp', 'sendEmailVerification']);
    expect(auth.lastEmail, _email);
    expect(auth.lastPassword, _password);
    final saved = profiles.saved.single;
    expect(saved.id, 'test-user');
    expect(saved.name, 'Ada Lovelace');
    expect(saved.email, _email);
    expect(saved.homeUniversity, 'Sabanci University');
    expect(saved.major, 'Computer Science');
    expect(saved.minor, 'Economics');
    expect(saved.status, ExchangeStatus.returned);
    expect(router.state.uri.path, AppRoutes.verifyEmail);
    expect(router.state.uri.queryParameters['email'], _email);
  });

  testWidgets('An email that is already registered shows a message and '
      'saves nothing', (tester) async {
    final auth = FakeAuthRepository(
      actionError: FirebaseAuthException(code: 'email-already-in-use'),
    );
    final profiles = FakeProfileRepository();
    final router = await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _tap(tester, find.text('Create account'));
    expect(
      find.text('This email is already registered. Try logging in.'),
      findsOneWidget,
    );
    expect(auth.calls, ['signUp']);
    expect(profiles.saved, isEmpty);
    expect(router.state.uri.path, AppRoutes.signUpProfile);
  });

  testWidgets('After a failed profile save the retry does not sign up '
      'again', (tester) async {
    final auth = FakeAuthRepository();
    final profiles = FakeProfileRepository(
      saveError: FirebaseException(
        plugin: 'cloud_firestore',
        code: 'unavailable',
      ),
    );
    final router = await _openSignUp(tester, auth: auth, profiles: profiles);
    await _completeAccountStep(tester);
    await _fillProfileStep(tester);
    await _tap(tester, find.text('Create account'));
    expect(
      find.text('No connection. Try again when you are online.'),
      findsOneWidget,
    );
    expect(auth.calls, ['signUp']);
    expect(router.state.uri.path, AppRoutes.signUpProfile);

    // Let the error SnackBar disappear so it cannot cover the button.
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    profiles.saveError = null;
    await _tap(tester, find.text('Create account'));
    // The account already exists, so only the save and the mail are repeated.
    expect(auth.calls, ['signUp', 'sendEmailVerification']);
    expect(profiles.saved, hasLength(1));
    expect(router.state.uri.path, AppRoutes.verifyEmail);
  });
}
