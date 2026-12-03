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

class FakeAuthRepository extends Fake implements AuthRepository {
  final events = StreamController<AuthSession?>.broadcast();
  @override
  AuthSession? currentSession;
  @override
  Stream<AuthSession?> sessionChanges() => events.stream;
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
