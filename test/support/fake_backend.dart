import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
import 'package:erasmus_hub/services/repositories/profile_repository.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApp extends Fake implements FirebaseApp {}

class FakeFirestore extends Fake implements FirebaseFirestore {}

class FakeFirebaseAuth extends Fake implements FirebaseAuth {}

FirebaseServices fakeServices() => FirebaseServices(
  app: FakeApp(),
  auth: FakeFirebaseAuth(),
  firestore: FakeFirestore(),
);

/// Controllable auth double: no Firebase plugins, network or real accounts.
/// Set [actionError] to exercise a failed action; use [emitSession] for external
/// auth/verification updates. SDK client Fakes above fail on unexpected use.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({AuthSession? initialSession, this.actionError})
    : currentSession = initialSession;

  final events = StreamController<AuthSession?>.broadcast();
  @override
  AuthSession? currentSession;
  Object? actionError;
  String? lastEmail;
  String? lastPassword;
  final List<String> calls = [];

  @override
  Stream<AuthSession?> sessionChanges() => Stream.multi((listener) {
    final subscription = events.stream.listen(
      (session) {
        currentSession = session;
        listener.add(session);
      },
      onError: listener.addError,
      onDone: listener.close,
    );
    listener.onCancel = subscription.cancel;
    listener.add(currentSession);
  });

  void emitSession(AuthSession? session) {
    currentSession = session;
    events.add(session);
  }

  void _record(String action) {
    calls.add(action);
    final error = actionError;
    if (error != null) throw error;
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    lastEmail = email;
    lastPassword = password;
    _record('signIn');
    emitSession(
      AuthSession(uid: 'test-user', email: email.trim(), emailVerified: false),
    );
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    lastEmail = email;
    lastPassword = password;
    _record('signUp');
    emitSession(
      AuthSession(uid: 'test-user', email: email.trim(), emailVerified: false),
    );
  }

  @override
  Future<void> signOut() async {
    _record('signOut');
    emitSession(null);
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    lastEmail = email;
    _record('sendPasswordReset');
  }

  @override
  Future<void> sendEmailVerification() async {
    _record('sendEmailVerification');
    if (currentSession == null) throw StateError('No authenticated user.');
  }

  @override
  Future<void> refreshSession() async {
    _record('refreshSession');
    if (currentSession == null) throw StateError('No authenticated user.');
    // Verification is controlled explicitly by emitSession, not auto-approved.
    emitSession(currentSession);
  }

  Future<void> dispose() => events.close();
}

/// Never touches Firestore; the profile stays in its loading state.
class FakeProfileRepository implements ProfileRepository {
  @override
  Stream<UserProfile?> watchProfile(String uid) => const Stream.empty();
  @override
  Future<void> saveProfile(UserProfile profile) async {}
  @override
  Future<void> deleteProfile(String uid) async {}
}
