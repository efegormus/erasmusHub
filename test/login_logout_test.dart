import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/pump_app.dart';

Future<void> _fillAndSubmit(WidgetTester tester) async {
  await tester.enterText(
    find.byType(TextFormField).first,
    ' student@sabanciuniv.edu ',
  );
  await tester.enterText(find.byType(TextFormField).last, 'password123');
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Login signs in through the auth repository and opens Home', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final router = await pumpApp(tester, authRepository: auth);
    await _fillAndSubmit(tester);
    expect(auth.calls, ['signIn']);
    expect(auth.lastEmail, 'student@sabanciuniv.edu');
    expect(router.state.uri.path, '/');
  });

  testWidgets('A failed login shows a readable message and stays on Login', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      actionError: FirebaseAuthException(code: 'invalid-credential'),
    );
    addTearDown(auth.dispose);
    final router = await pumpApp(tester, authRepository: auth);
    await _fillAndSubmit(tester);
    expect(find.text('Email or password is incorrect.'), findsOneWidget);
    expect(router.state.uri.path, '/login');
  });

  testWidgets('Log out signs out and returns to Login', (tester) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'u1',
        email: 'student@sabanciuniv.edu',
        emailVerified: true,
      ),
    );
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      path: '/profile',
      authRepository: auth,
    );
    await tester.ensureVisible(find.text('Log out'));
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(auth.calls, ['signOut']);
    expect(router.state.uri.path, '/login');
  });
}
