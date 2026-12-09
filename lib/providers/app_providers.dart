import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../services/firebase_auth_repository.dart';
import '../services/firebase_services.dart';
import '../services/firestore_profile_repository.dart';
import '../services/firestore_university_repository.dart';
import '../services/firestore_post_repository.dart';
import '../services/repositories/auth_repository.dart';
import '../services/repositories/post_repository.dart';
import '../services/repositories/profile_repository.dart';
import '../services/link_launcher.dart';
import '../services/preferences_service.dart';
import 'settings_provider.dart';
import '../services/repositories/university_repository.dart';
import 'post_provider.dart';
import 'profile_provider.dart';
import 'session_provider.dart';
import 'university_provider.dart';

class AppProviders extends StatelessWidget {
  const AppProviders({
    super.key,
    required this.services,
    required this.child,
    this.authRepository,
    this.profileRepository,
    this.preferencesService,
    this.linkLauncher,
    this.universityRepository,
    this.postRepository,
  });

  final FirebaseServices services;
  final Widget child;
  final AuthRepository? authRepository;
  final ProfileRepository? profileRepository;
  final PreferencesService? preferencesService;
  final LinkLauncher? linkLauncher;
  final UniversityRepository? universityRepository;
  final PostRepository? postRepository;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      Provider<PreferencesService>(
        create: (_) => preferencesService ?? PreferencesService(),
      ),
      Provider<LinkLauncher>(
        create: (_) => linkLauncher ?? const UrlLauncherLinkLauncher(),
      ),
      ChangeNotifierProvider<SettingsProvider>(
        create: (context) =>
            SettingsProvider(context.read<PreferencesService>()),
      ),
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
      Provider<ProfileRepository>(
        create: (context) =>
            profileRepository ??
            FirestoreProfileRepository(context.read<FirebaseFirestore>()),
      ),
      ChangeNotifierProxyProvider<SessionProvider, ProfileProvider>(
        create: (context) => ProfileProvider(context.read<ProfileRepository>()),
        update: (context, session, profile) =>
            (profile ?? ProfileProvider(context.read<ProfileRepository>()))
              ..bind(session.session?.uid),
        lazy: false,
      ),
      Provider<UniversityRepository>(
        create: (context) =>
            universityRepository ??
            FirestoreUniversityRepository(context.read<FirebaseFirestore>()),
      ),
      Provider<PostRepository>(
        create: (context) =>
            postRepository ??
            FirestorePostRepository(context.read<FirebaseFirestore>()),
      ),
      ChangeNotifierProxyProvider<SessionProvider, PostProvider>(
        // bind restarts the My posts listener when the account changes.
        create: (context) => PostProvider(context.read<PostRepository>()),
        update: (context, session, posts) =>
            (posts ?? PostProvider(context.read<PostRepository>()))
              ..bind(session.session?.uid),
      ),
      ChangeNotifierProxyProvider<SessionProvider, UniversityProvider>(
        // Created lazily when Home first reads it (Home is behind the auth
        // guard); bindUser restarts the listener when the account changes.
        create: (context) =>
            UniversityProvider(context.read<UniversityRepository>()),
        update: (context, session, universities) =>
            universities!..bindUser(session.session?.uid),
      ),
    ],
    child: child,
  );
}
