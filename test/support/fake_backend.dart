import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:erasmus_hub/services/firebase_services.dart';
import 'package:erasmus_hub/services/repositories/auth_repository.dart';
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
