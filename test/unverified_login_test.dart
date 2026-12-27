import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/pump_app.dart';

const _unverified = AuthSession(
  uid: 'student',
  email: 'student@sabanciuniv.edu',
  emailVerified: false,
);

const _verified = AuthSession(
  uid: 'student',
  email: 'student@sabanciuniv.edu',
  emailVerified: true,
);

Future<void> _logIn(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).first,
    'student@sabanciuniv.edu',
  );
  await tester.enterText(find.byType(TextFormField).last, 'password123');
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
}

void main() {
  for (final path in ['/', '/places', '/matches', '/profile', '/profile/edit']) {
    testWidgets('Unverified account opening $path is sent to Verify email', (
      tester,
    ) async {
      final auth = FakeAuthRepository(initialSession: _unverified);
      addTearDown(auth.dispose);
      final router = await pumpApp(tester, path: path, authRepository: auth);
      expect(router.state.uri.path, '/verify-email');
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });
  }

  testWidgets('A verified account opens its protected page', (tester) async {
    final auth = FakeAuthRepository(initialSession: _verified);
    addTearDown(auth.dispose);
    final router = await pumpApp(tester, path: '/profile', authRepository: auth);
    expect(router.state.uri.path, '/profile');
  });

  testWidgets('Logging in with an unverified account opens Verify email', (
    tester,
  ) async {
    final auth = FakeAuthRepository(signInVerified: false);
    addTearDown(auth.dispose);
    final router = await pumpApp(tester, authRepository: auth);
    await _logIn(tester);
    expect(auth.calls, ['signIn']);
    expect(router.state.uri.path, '/verify-email');
    expect(
      find.text('Your email is not verified yet. Please open the link we sent.'),
      findsOneWidget,
    );
    expect(find.byType(NavigationBar), findsNothing);

    // Resend is available at once, because no link was just sent.
    await tester.tap(find.text('Resend link'));
    await tester.pumpAndSettle();
    expect(find.text('A new verification link was sent.'), findsOneWidget);

    // After verifying, the same screen lets the user in.
    auth.emitSession(
      const AuthSession(
        uid: 'test-user',
        email: 'student@sabanciuniv.edu',
        emailVerified: true,
      ),
    );
    await tester.tap(find.text('I verified my email'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/');
  });

  testWidgets('Logging in with a verified account opens Home', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final router = await pumpApp(tester, authRepository: auth);
    await _logIn(tester);
    expect(router.state.uri.path, '/');
  });

  testWidgets('Resend explains the Firebase request limit', (tester) async {
    final auth = FakeAuthRepository(initialSession: _unverified);
    addTearDown(auth.dispose);
    await pumpApp(
      tester,
      path: '/verify-email?notVerified=1',
      authRepository: auth,
    );
    auth.actionError = FirebaseAuthException(code: 'too-many-requests');
    await tester.tap(find.text('Resend link'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Too many requests. Please wait a few minutes before requesting '
        'another email.',
      ),
      findsOneWidget,
    );
  });
}
