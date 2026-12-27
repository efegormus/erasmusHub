import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../fixtures/profile_data.dart';

import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/models/exchange_experience.dart';
import 'package:erasmus_hub/models/user_profile.dart';
import 'package:erasmus_hub/services/link_launcher.dart';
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
  FakeAuthRepository({
    AuthSession? initialSession,
    this.actionError,
    this.signInVerified = true,
  }) : currentSession = initialSession;

  /// Whether [signIn] returns an account whose e-mail is already verified.
  /// New accounts from [signUp] always start unverified.
  bool signInVerified;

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
      AuthSession(
        uid: 'test-user',
        email: email.trim(),
        emailVerified: signInVerified,
      ),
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

  @override
  Future<void> reauthenticate(String password) async {
    lastPassword = password;
    _record('reauthenticate');
  }

  @override
  Future<void> deleteAccount() async {
    _record('deleteAccount');
    emitSession(null);
  }

  Future<void> dispose() => events.close();
}

/// In-memory profile backend: no Firestore, network or real accounts.
/// Emits [profile] (the placeholder user by default) and re-emits after a save.
/// Set [saveError] to exercise a failed save.
class FakeProfileRepository implements ProfileRepository {
  /// [hasProfile] false means the user document does not exist (empty state).
  /// [watchError] makes the profile stream fail (error state).
  FakeProfileRepository({
    UserProfile? profile,
    bool hasProfile = true,
    this.saveError,
    this.watchError,
  }) : _profile = hasProfile ? (profile ?? kCurrentUser) : null;

  final _updates = StreamController<UserProfile?>.broadcast();
  UserProfile? _profile;
  Object? saveError;
  Object? watchError;
  final List<UserProfile> saved = [];

  /// Profiles of other students, by uid, for [getProfile]. A uid in
  /// [getProfileErrors] makes the read fail.
  final Map<String, UserProfile> others = {};
  final Map<String, Object> getProfileErrors = {};
  final List<String> getProfileCalls = [];

  @override
  Future<UserProfile?> getProfile(String uid) async {
    getProfileCalls.add(uid);
    final error = getProfileErrors[uid];
    if (error != null) throw error;
    return others[uid];
  }

  @override
  Stream<UserProfile?> watchProfile(String uid) => Stream.multi((listener) {
    final error = watchError;
    if (error != null) {
      listener.addError(error);
      return;
    }
    final subscription = _updates.stream.listen(
      listener.add,
      onError: listener.addError,
    );
    listener.onCancel = subscription.cancel;
    listener.add(_profile);
  });

  @override
  Future<void> saveProfile(UserProfile profile) async {
    final error = saveError;
    if (error != null) throw error;
    saved.add(profile);
    _profile = profile;
    _updates.add(profile);
  }

  @override
  Future<void> saveExperience(String uid, ExchangeExperience experience) async {
    final error = saveError;
    if (error != null) throw error;
    final current = _profile;
    if (current == null) return;
    final list = [...current.experiences];
    final index = list.indexWhere((e) => e.id == experience.id);
    if (index == -1) {
      list.add(experience);
    } else {
      list[index] = experience;
    }
    _profile = current.copyWith(experiences: list);
    _updates.add(_profile);
  }

  @override
  Future<void> deleteExperience(String uid, String experienceId) async {
    final error = saveError;
    if (error != null) throw error;
    final current = _profile;
    if (current == null) return;
    _profile = current.copyWith(
      experiences: current.experiences
          .where((e) => e.id != experienceId)
          .toList(),
    );
    _updates.add(_profile);
  }

  /// The profile as the backend currently holds it.
  UserProfile? get current => _profile;

  @override
  Future<void> deleteProfile(String uid) async {
    _profile = null;
    _updates.add(null);
  }

  /// Pushes a stream error to every listener (a failed Firestore snapshot).
  void emitError(Object error) => _updates.addError(error);

  Future<void> dispose() => _updates.close();
}

/// Records the links the app tries to open; nothing leaves the test.
class FakeLinkLauncher implements LinkLauncher {
  FakeLinkLauncher({this.result = true});

  final bool result;
  final List<Uri> opened = [];

  @override
  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return result;
  }
}
