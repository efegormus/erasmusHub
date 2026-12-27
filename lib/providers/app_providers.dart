import '../core/utils/text_utils.dart';
import '../models/university.dart';
import '../models/student.dart';
import '../models/post.dart';

import 'dart:async';

import '../models/user_profile.dart';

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
import '../services/firestore_place_repository.dart';
import '../services/repositories/place_repository.dart';
import 'places_provider.dart';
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
import 'connectivity_provider.dart';
import '../services/connectivity_service.dart';
import 'university_provider.dart';

class AppProviders extends StatelessWidget {
  const AppProviders({
    super.key,
    required this.services,
    required this.child,
    this.connectivityService,
    this.authRepository,
    this.profileRepository,
    this.preferencesService,
    this.linkLauncher,
    this.matchStudents,
    this.universityRepository,
    this.postRepository,
    this.placeRepository,
  });

  final ConnectivityService? connectivityService;
  final FirebaseServices services;
  final Widget child;
  final AuthRepository? authRepository;
  final ProfileRepository? profileRepository;
  final PreferencesService? preferencesService;
  final List<Student>? matchStudents;
  final LinkLauncher? linkLauncher;
  final UniversityRepository? universityRepository;
  final PostRepository? postRepository;
  final PlaceRepository? placeRepository;

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<ConnectivityProvider>(
        create: (_) =>
            ConnectivityProvider(connectivityService ?? ConnectivityService()),
      ),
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
        create: (_) =>
            authRepository ??
            FirebaseAuthRepository(
              services.auth,
              waitForPendingWrites: services.firestore.waitForPendingWrites,
            ),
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
      StreamProvider<List<University>?>(
        initialData: null,
        create: (context) {
          final session = context.read<SessionProvider>();
          final repository = context.read<UniversityRepository>();
          return _whileSignedIn(
            session,
            // Same rule as UniversityProvider: unapproved universities are
            // shown only to the student who added them.
            () => repository.watchUniversities().map(
              (universities) => universities
                  .where((u) => u.isVisibleTo(session.session?.uid))
                  .toList(),
            ),
          );
        },
        catchError: (_, _) => const [],
      ),
      StreamProvider<AsyncSnapshot<List<Post>>>(
        initialData: const AsyncSnapshot.waiting(),
        create: (context) => _whileSignedIn<Post>(
          context.read<SessionProvider>(),
          context.read<PostRepository>().watchPosts,
        ).map((posts) => AsyncSnapshot.withData(ConnectionState.active, posts)),
        catchError: (_, error) => AsyncSnapshot.withError(
          ConnectionState.active,
          error ?? StateError('Post stream failed'),
        ),
      ),
      ProxyProvider<AsyncSnapshot<List<Post>>, List<Student>?>(
        update: (_, snapshot, _) =>
            matchStudents ??
            (snapshot.hasData ? returnedAuthors(snapshot.requireData) : null),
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
      Provider<PlaceRepository>(
        create: (context) =>
            placeRepository ??
            FirestorePlaceRepository(context.read<FirebaseFirestore>()),
      ),
      ChangeNotifierProxyProvider<SessionProvider, PlacesProvider>(
        // bindUser starts the Places listener only for a signed-in user.
        create: (context) => PlacesProvider(
          context.read<PlaceRepository>(),
          context.read<PreferencesService>(),
        ),
        update: (context, session, places) =>
            places!..bindUser(session.session?.uid),
      ),
    ],
    child: child,
  );
}

/// Only self-declared returnees who opted in through a published post.
/// Never read another student's private profile or contact fields.
List<Student> returnedAuthors(List<Post> posts) {
  final result = <Student>[];
  final seen = <(String, String, String)>{};
  for (final post in posts) {
    final uid = post.authorId;
    if (!post.showInMatches ||
        uid == null ||
        uid.isEmpty ||
        post.author.trim().isEmpty ||
        post.major.trim().isEmpty ||
        !seen.add((uid, post.universityId, normalizeDepartment(post.major)))) {
      continue;
    }
    result.add(
      Student(
        id: uid,
        name: capitalizeWords(post.author),
        homeUniversity: '',
        department: normalizeDepartment(post.major),
        hostUniversity: post.universityName,
        term: post.term,
        status: ExchangeStatus.returned,
      ),
    );
  }
  return result;
}

/// Stop shared directory listeners at logout and reconnect for the next UID.
Stream<List<T>> _whileSignedIn<T>(
  SessionProvider session,
  Stream<List<T>> Function() watch,
) => Stream.multi((output) {
  StreamSubscription<List<T>>? active;
  String? uid;
  void refresh() {
    final next = session.session?.uid;
    if (next == uid) return;
    uid = next;
    unawaited(active?.cancel());
    active = null;
    if (uid == null) {
      output.add(<T>[]);
    } else {
      active = watch().listen(output.add, onError: output.addError);
    }
  }

  session.addListener(refresh);
  refresh();
  output.onCancel = () async {
    session.removeListener(refresh);
    await active?.cancel();
  };
});
