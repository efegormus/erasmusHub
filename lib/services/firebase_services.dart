import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Clients are created only after initialization, and can be supplied in tests.
class FirebaseServices {
  const FirebaseServices({
    required this.app,
    required this.auth,
    required this.firestore,
  });

  factory FirebaseServices.fromApp(FirebaseApp app) => FirebaseServices(
    app: app,
    auth: FirebaseAuth.instanceFor(app: app),
    firestore: FirebaseFirestore.instanceFor(app: app),
  );

  final FirebaseApp app;
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;
}
