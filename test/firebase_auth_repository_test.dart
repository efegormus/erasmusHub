import 'dart:async';

import 'package:erasmus_hub/services/firebase_auth_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

class TestUser extends Fake implements User {
  @override
  String get uid => 'user-1';
  @override
  String? get email => 'student@university.edu';
  @override
  bool get emailVerified => true;
  bool verificationSent = false;
  bool reloaded = false;
  bool reauthenticated = false;
  bool deleted = false;
  @override
  Future<UserCredential> reauthenticateWithCredential(
    AuthCredential credential,
  ) async {
    reauthenticated = true;
    return TestCredential();
  }

  @override
  Future<void> delete() async {
    deleted = true;
  }

  @override
  Future<void> sendEmailVerification([
    ActionCodeSettings? actionCodeSettings,
  ]) async {
    verificationSent = true;
  }

  @override
  Future<void> reload() async {
    reloaded = true;
  }
}

class TestCredential extends Fake implements UserCredential {}

class TestAuth extends Fake implements FirebaseAuth {
  @override
  User? currentUser;
  final events = StreamController<User?>.broadcast();
  String? receivedEmail;
  String? receivedPassword;
  bool signedOut = false;
  bool registered = false;
  @override
  Stream<User?> userChanges() => events.stream;
  @override
  Future<UserCredential> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    receivedEmail = email;
    receivedPassword = password;
    return TestCredential();
  }

  @override
  Future<UserCredential> createUserWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    registered = true;
    receivedEmail = email;
    receivedPassword = password;
    return TestCredential();
  }

  @override
  Future<void> signOut() async {
    signedOut = true;
  }

  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    receivedEmail = email;
  }
}

void main() {
  test('Auth adapter maps identity and signed-out events', () async {
    final auth = TestAuth()..currentUser = TestUser();
    final repository = FirebaseAuthRepository(auth);
    expect(repository.currentSession!.uid, 'user-1');
    final events = repository.sessionChanges().toList();
    auth.events.add(auth.currentUser);
    auth.events.add(null);
    await auth.events.close();
    final values = await events;
    expect(values.first!.emailVerified, isTrue);
    expect(values.last, isNull);
  });

  test(
    'Auth adapter normalizes email but preserves passwords exactly',
    () async {
      final auth = TestAuth();
      final repository = FirebaseAuthRepository(auth);
      await repository.signIn(
        email: ' student@university.edu ',
        password: ' pass 123 ',
      );
      expect(auth.receivedEmail, 'student@university.edu');
      expect(auth.receivedPassword, ' pass 123 ');
      await repository.signUp(
        email: ' other@university.edu ',
        password: ' new 1234 ',
      );
      expect(auth.registered, isTrue);
      expect(auth.receivedPassword, ' new 1234 ');
      await repository.sendPasswordReset(' reset@university.edu ');
      expect(auth.receivedEmail, 'reset@university.edu');
      await repository.signOut();
      expect(auth.signedOut, isTrue);
      await auth.events.close();
    },
  );

  test(
    'Verification and reload require a session and use the active user',
    () async {
      final auth = TestAuth();
      final repository = FirebaseAuthRepository(auth);
      expect(repository.sendEmailVerification, throwsStateError);
      expect(repository.refreshSession, throwsStateError);
      final user = TestUser();
      auth.currentUser = user;
      await repository.sendEmailVerification();
      await repository.refreshSession();
      expect(user.verificationSent, isTrue);
      expect(user.reloaded, isTrue);
      await auth.events.close();
    },
  );

  test('Account deletion reauthenticates, then deletes the user', () async {
    final user = TestUser();
    final repository = FirebaseAuthRepository(TestAuth()..currentUser = user);
    await repository.reauthenticate('secret-123');
    await repository.deleteAccount();
    expect(user.reauthenticated, isTrue);
    expect(user.deleted, isTrue);
  });

  test('Account deletion without a signed-in user fails clearly', () {
    final repository = FirebaseAuthRepository(TestAuth());
    expect(() => repository.deleteAccount(), throwsStateError);
  });
}
