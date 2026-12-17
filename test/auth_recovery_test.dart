import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/pump_app.dart';
import 'support/fake_backend.dart';

import 'package:erasmus_hub/services/repositories/auth_repository.dart';

void main() {
  testWidgets('A failed reset stays on the form and allows retry', (
    tester,
  ) async {
    final auth = FakeAuthRepository(actionError: StateError('offline'));
    addTearDown(auth.dispose);
    await pumpApp(tester, path: '/forgot-password', authRepository: auth);
    await tester.enterText(find.byType(TextFormField), 'student@mit.edu');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsNothing);
    expect(
      find.text('Something went wrong. Please try again.'),
      findsOneWidget,
    );
    auth.actionError = null;
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('Check your email'), findsOneWidget);
  });

  testWidgets('Forgot password goes through its three states', (tester) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    await pumpApp(tester, path: '/forgot-password', authRepository: auth);
    expect(find.text('name.surname@university.edu'), findsOneWidget);
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(find.text('This field is required.'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField), 'me@gmail.com');
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    expect(
      find.text('Please use your university email (.edu or .edu.tr).'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byType(TextFormField),
      'name.surname@university.edu',
    );
    await tester.tap(find.text('Send reset link'));
    await tester.pumpAndSettle();
    // State 2: link sent, resend locked.
    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('name.surname@university.edu'), findsOneWidget);
    expect(find.byType(TextFormField), findsNothing);
    expect(find.text('03:00'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('02:59'), findsOneWidget);
    await tester.tap(find.text('Resend link'));
    await tester.pumpAndSettle();
    expect(find.text('A new reset link was sent.'), findsNothing);

    // State 3: resend available after three minutes.
    await tester.pump(const Duration(minutes: 3));
    expect(
      find.text('Did not get it? You can send the link again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Resend link'));
    await tester.pumpAndSettle();
    expect(auth.calls, ['sendPasswordReset', 'sendPasswordReset']);
    expect(find.text('A new reset link was sent.'), findsOneWidget);
    expect(find.text('03:00'), findsOneWidget);
  });

  testWidgets('Verify email: waiting, not verified, resend and Home', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'student',
        email: 'utku.batmaz@sabanciuniv.edu',
        emailVerified: false,
      ),
    );
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      authRepository: auth,
      path: '/verify-email?email=utku.batmaz%40sabanciuniv.edu',
    );
    expect(find.text('utku.batmaz@sabanciuniv.edu'), findsOneWidget);
    expect(find.text('You can request a new link in 03:00'), findsOneWidget);

    await tester.tap(find.text('I verified my email'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Your email is not verified yet. Please open the link we sent.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('You can request a new link'), findsNothing);

    await tester.tap(find.text('Resend link'));
    await tester.pumpAndSettle();
    expect(find.text('A new verification link was sent.'), findsOneWidget);
    expect(find.text('Verification link sent to'), findsOneWidget);

    await tester.tap(find.text('I verified my email'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/verify-email');
    expect(auth.calls, [
      'refreshSession',
      'sendEmailVerification',
      'refreshSession',
    ]);
    auth.emitSession(
      const AuthSession(
        uid: 'student',
        email: 'utku.batmaz@sabanciuniv.edu',
        emailVerified: true,
      ),
    );
    await tester.tap(find.text('I verified my email'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/');
  });

  testWidgets('Auto verification retries quietly and stops after Home', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'student',
        email: 'student@university.edu',
        emailVerified: false,
      ),
      actionError: StateError('offline'),
    );
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      path: '/verify-email',
      authRepository: auth,
    );
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 4));
    expect(auth.calls, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump(const Duration(seconds: 4));
    expect(auth.calls, ['refreshSession']);
    expect(find.byType(SnackBar), findsNothing);
    auth.actionError = null;
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.textContaining('Your email is not verified'), findsNothing);
    expect(find.textContaining('You can request a new link'), findsOneWidget);
    auth.currentSession = const AuthSession(
      uid: 'student',
      email: 'student@university.edu',
      emailVerified: true,
    );
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/');
    await tester.pump(const Duration(seconds: 8));
    expect(auth.calls.where((call) => call == 'refreshSession'), hasLength(3));
  });

  testWidgets('Leaving verification cancels polling', (tester) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'student',
        email: 'student@university.edu',
        emailVerified: false,
      ),
    );
    addTearDown(auth.dispose);
    await pumpApp(tester, path: '/verify-email', authRepository: auth);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 8));
    expect(auth.calls, ['signOut']);
    expect(auth.currentSession, isNull);
  });

  testWidgets('Verify email: Change email goes back to sign up', (
    tester,
  ) async {
    final router = await pumpApp(tester, path: '/verify-email');
    expect(find.text('your university email'), findsOneWidget);
    await tester.tap(find.text('Change email'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/sign-up');
  });
}
