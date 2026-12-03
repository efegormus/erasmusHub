import 'dart:async';

import 'package:erasmus_hub/app_bootstrap.dart';
import 'package:erasmus_hub/providers/app_providers.dart';
import 'package:erasmus_hub/providers/session_provider.dart';
import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'support/fake_backend.dart';

void main() {
  testWidgets('Startup waits for Firebase before building feature providers', (
    tester,
  ) async {
    final ready = Completer<FirebaseServices>();
    var built = false;
    await tester.pumpWidget(
      AppBootstrap(
        initialize: () => ready.future,
        builder: (_) {
          built = true;
          return const MaterialApp(home: Text('Ready'));
        },
      ),
    );
    expect(built, isFalse);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    ready.complete(fakeServices());
    await tester.pumpAndSettle();
    expect(built, isTrue);
    expect(find.text('Ready'), findsOneWidget);
  });

  testWidgets('Startup failure is recoverable and retry blocks repeated taps', (
    tester,
  ) async {
    var attempts = 0;
    final retry = Completer<FirebaseServices>();
    await tester.pumpWidget(
      AppBootstrap(
        initialize: () {
          attempts++;
          if (attempts == 1) throw StateError('Private backend detail');
          return retry.future;
        },
        builder: (_) => const MaterialApp(home: Text('Ready')),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Private backend detail'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pump();
    expect(attempts, 2);
    expect(find.text('Try again'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    retry.complete(fakeServices());
    await tester.pumpAndSettle();
    expect(find.text('Ready'), findsOneWidget);
  });

  testWidgets(
    'Providers expose clients and dispose the owned session listener',
    (tester) async {
      final repository = FakeAuthRepository();
      final services = fakeServices();
      await tester.pumpWidget(
        AppProviders(
          services: services,
          authRepository: repository,
          profileRepository: FakeProfileRepository(),
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                expect(context.read<FirebaseServices>(), same(services));
                expect(context.read<AuthRepository>(), same(repository));
                final session = context.watch<SessionProvider>();
                return Text(session.session?.uid ?? 'Signed out');
              },
            ),
          ),
        ),
      );
      expect(repository.events.hasListener, isTrue);
      repository.events.add(
        const AuthSession(
          uid: 'student-1',
          email: 'student@university.edu',
          emailVerified: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('student-1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(repository.events.hasListener, isFalse);
      await repository.events.close();
    },
  );

  test(
    'Session tracks sign-in, verification, sign-out and recoverable errors',
    () async {
      final repository = FakeAuthRepository();
      final provider = SessionProvider(repository);
      expect(provider.isLoading, isTrue);
      repository.events.add(
        const AuthSession(
          uid: 'u1',
          email: 'student@university.edu',
          emailVerified: false,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.isLoading, isFalse);
      expect(provider.isAuthenticated, isTrue);
      expect(provider.session!.emailVerified, isFalse);
      repository.events.add(
        const AuthSession(
          uid: 'u1',
          email: 'student@university.edu',
          emailVerified: true,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(provider.session!.emailVerified, isTrue);
      repository.events.addError(StateError('Unavailable'));
      await Future<void>.delayed(Duration.zero);
      expect(provider.error, isA<StateError>());
      expect(provider.isAuthenticated, isFalse);
      repository.events.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(provider.error, isNull);
      expect(provider.session, isNull);
      provider.dispose();
      expect(repository.events.hasListener, isFalse);
      await repository.events.close();
    },
  );
}
