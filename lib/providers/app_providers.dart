import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../services/firebase_auth_repository.dart';
import '../services/firebase_services.dart';
import '../services/repositories/auth_repository.dart';
import 'session_provider.dart';

class AppProviders extends StatelessWidget {
  const AppProviders({
    super.key,
    required this.services,
    required this.child,
    this.authRepository,
  });

  final FirebaseServices services;
  final Widget child;
  final AuthRepository? authRepository;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<FirebaseServices>.value(value: services),
      Provider<FirebaseApp>.value(value: services.app),
      Provider<FirebaseAuth>.value(value: services.auth),
      Provider<FirebaseFirestore>.value(value: services.firestore),
      Provider<AuthRepository>(
        create: (_) => authRepository ?? FirebaseAuthRepository(services.auth),
      ),
      ChangeNotifierProvider<SessionProvider>(
        create: (context) => SessionProvider(context.read<AuthRepository>()),
        lazy: false,
      ),
    ],
    child: child,
  );
}
