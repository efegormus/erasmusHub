import 'package:erasmus_hub/app.dart';
import 'package:erasmus_hub/app_bootstrap.dart';
import 'package:erasmus_hub/providers/session_provider.dart';
import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_backend.dart';
import 'support/pump_app.dart';

void main() {
  testWidgets('pumpApp exposes the real provider tree with offline defaults', (
    tester,
  ) async {
    final router = await pumpApp(tester);
    final context = tester.element(find.byType(ErasmusHubApp));
    expect(router.state.uri.path, '/login');
    expect(context.read<AuthRepository>(), isA<FakeAuthRepository>());
    expect(context.read<FirebaseServices>().auth, isA<FakeFirebaseAuth>());
    expect(context.read<SessionProvider>().isLoading, isFalse);
    expect(context.read<SessionProvider>().isAuthenticated, isFalse);
    expect(find.byType(AppBootstrap), findsNothing);
  });

  testWidgets('Auth and session providers share the supplied fake', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      initialSession: const AuthSession(
        uid: 'returning-student',
        email: 'student@university.edu',
        emailVerified: true,
      ),
    );
    addTearDown(auth.dispose);
    final services = fakeServices();
    await pumpApp(
      tester,
      path: '/profile',
      authRepository: auth,
      services: services,
    );
    final context = tester.element(find.byType(ErasmusHubApp));
    final session = context.read<SessionProvider>();
    expect(context.read<AuthRepository>(), same(auth));
    expect(context.read<FirebaseServices>(), same(services));
    expect(session.session!.uid, 'returning-student');
    expect(session.session!.emailVerified, isTrue);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(session.session, isNull);
    await auth.signIn(
      email: 'student@university.edu',
      password: ' demo password ',
    );
    await tester.pumpAndSettle();
    expect(session.session!.uid, 'test-user');
    expect(auth.lastPassword, ' demo password ');
  });

  testWidgets(
    'A second pump uses new providers and releases the old listener',
    (tester) async {
      final first = FakeAuthRepository();
      final second = FakeAuthRepository();
      addTearDown(first.dispose);
      addTearDown(second.dispose);
      await pumpApp(tester, authRepository: first);
      expect(first.events.hasListener, isTrue);
      await pumpApp(tester, authRepository: second);
      expect(first.events.hasListener, isFalse);
      expect(second.events.hasListener, isTrue);
      final context = tester.element(find.byType(ErasmusHubApp));
      expect(context.read<AuthRepository>(), same(second));
    },
  );

  testWidgets('Auth failure is controllable and does not fabricate a session', (
    tester,
  ) async {
    final error = FirebaseAuthException(code: 'email-already-in-use');
    final auth = FakeAuthRepository(actionError: error);
    addTearDown(auth.dispose);
    await pumpApp(tester, authRepository: auth);
    final session = tester
        .element(find.byType(ErasmusHubApp))
        .read<SessionProvider>();
    await expectLater(
      auth.signUp(email: 'student@university.edu', password: 'demo-password'),
      throwsA(same(error)),
    );
    expect(session.isAuthenticated, isFalse);
    auth.actionError = null;
    await auth.signUp(
      email: 'student@university.edu',
      password: 'demo-password',
    );
    await tester.pumpAndSettle();
    expect(session.session!.emailVerified, isFalse);
    await auth.sendEmailVerification();
    await auth.refreshSession();
    await tester.pumpAndSettle();
    expect(session.session!.emailVerified, isFalse);
    auth.emitSession(
      const AuthSession(
        uid: 'test-user',
        email: 'student@university.edu',
        emailVerified: true,
      ),
    );
    await tester.pumpAndSettle();
    expect(session.session!.emailVerified, isTrue);
    expect(auth.calls, [
      'signUp',
      'signUp',
      'sendEmailVerification',
      'refreshSession',
    ]);
  });
}
