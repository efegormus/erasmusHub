import 'package:erasmus_hub/core/router/app_router.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_backend.dart';
import 'support/pump_app.dart';

const signedIn = AuthSession(
  uid: 'student',
  email: 'student@mit.edu',
  emailVerified: false,
);

class PendingAuth extends FakeAuthRepository {
  @override
  Stream<AuthSession?> sessionChanges() => events.stream;
}

void main() {
  for (final path in [
    '/',
    '/profile',
    '/profile/edit',
    '/profile/posts',
    '/profile/exchanges/new',
    '/posts/new?universityId=tu-delft',
    '/posts/post1',
    '/places',
    '/places/new',
    '/matches',
    '/universities/tu-delft',
  ]) {
    testWidgets('Signed-out deep link $path resolves to login', (tester) async {
      final auth = FakeAuthRepository();
      addTearDown(auth.dispose);
      final router = await pumpApp(tester, path: path, authRepository: auth);
      expect(router.state.uri.path, '/login');
      expect(find.text('Log in'), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    });
  }

  testWidgets(
    'Logout clears protected stack and refuses push and browser history',
    (tester) async {
      final auth = FakeAuthRepository(initialSession: signedIn);
      addTearDown(auth.dispose);
      final router = await pumpApp(
        tester,
        path: '/profile',
        authRepository: auth,
      );
      router.push<void>('/profile/edit');
      await tester.pumpAndSettle();
      await auth.signOut();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');
      expect(router.canPop(), isFalse);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');
      router.go('/profile/edit'); // A stale browser-history URL is guarded too.
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');
      router.push<void>('/posts/new');
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/login');
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets(
    'Waits for restored session before rendering protected deep link',
    (tester) async {
      final auth = PendingAuth();
      addTearDown(auth.dispose);
      final router = await pumpApp(
        tester,
        path: '/posts/new?universityId=tu-delft',
        authRepository: auth,
        settle: false,
      );
      await tester.pump();
      expect(router.state.uri.path, sessionLoadingPath);
      expect(find.text('New post'), findsNothing);
      auth.emitSession(signedIn);
      await tester.pumpAndSettle();
      expect(router.state.uri.toString(), '/posts/new?universityId=tu-delft');
      expect(find.text('New post'), findsOneWidget);
    },
  );

  testWidgets('Failed session restoration sends protected route to login', (
    tester,
  ) async {
    final auth = PendingAuth();
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      path: '/profile',
      authRepository: auth,
      settle: false,
    );
    await tester.pump();
    auth.events.addError(StateError('session unavailable'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/login');
  });

  testWidgets('Verification prototype cannot bypass missing authentication', (
    tester,
  ) async {
    final auth = FakeAuthRepository();
    addTearDown(auth.dispose);
    final router = await pumpApp(
      tester,
      path: '/verify-email',
      authRepository: auth,
    );
    await tester.tap(find.text('I verified my email'));
    await tester.pump();
    await tester.tap(find.text('I verified my email'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/login');
  });
}
