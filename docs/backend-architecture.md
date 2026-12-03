# Firebase bootstrap and provider contracts

## Merge dependency and current status

This branch is based on `feat/efe-firebase-setup`. Review it against that branch;
merge the setup first and retarget this PR to main afterwards. Shared feedback
widgets are independent and can merge separately.

The real project is `erasmushub-group25-2026`. Client config, Email/Password Auth
and the default Firestore database are provisioned in the setup branch.
Widget tests remain independent of SDK plugins.

## Startup

`main.dart` initializes Flutter bindings and runs `AppBootstrap`. Its initializer
awaits `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
using generated client configuration on Android and iOS, then creates `FirebaseServices`.
Android needs the Google services Gradle plugin/resources, and iOS needs the
bundled GoogleService-Info.plist; the setup script configures both. No web/desktop
Firebase target is claimed. Initialization failure shows a retry action without
exposing raw backend errors. A retry cannot start another attempt while pending.

On success `AppProviders` wraps `ErasmusHubApp` with MultiProvider:

- Initialized FirebaseApp, FirebaseAuth, FirebaseFirestore and FirebaseServices.
- AuthRepository, backed by FirebaseAuthRepository.
- SessionProvider, owning and disposing one auth-change subscription. It exposes
  loading, session, authentication and error state. Verification refresh uses
  Firebase userChanges, not only sign-in/sign-out events.

SDK clients belong to the process; providers do not delete the Firebase app when
widgets unmount. The SessionProvider owns its subscription and cancels it.

## Repository interfaces

`lib/services/repositories/` defines AuthRepository, ProfileRepository,
PostRepository, UniversityRepository, PlaceRepository and MatchRepository using
the existing domain models. Missing individual documents are null; failures stay
errors rather than becoming empty lists. Create operations return the assigned
ID. Implementations must enforce ownership via Firebase security rules; the
interfaces are not an authorization boundary.

Only AuthRepository has a concrete Firebase adapter in this task. Firestore
adapters, serialization, queries/indexes, rules and screen migration belong to
feature follow-ups; unimplemented contracts are not injected as working services.

The existing login/sign-up/profile/posts screens still use their prototype
behavior. This task does not add auth guards or claim real sign-in is wired to
Login. Feature owners can use `context.read<AuthRepository>()` for actions and
`context.watch<SessionProvider>()` for state when integrating those flows. Email
input is trimmed; password bytes are preserved, including spaces.

## Verification

- `flutter analyze`: clean.
- `flutter test`: 134 passing, including startup gating/retry, provider injection,
  session/error/verification updates and subscription disposal, and auth adapter
  identity/credential behavior.
- `flutter build apk --debug`: successful.
- Pixel 8 Android smoke check: initialized project `erasmushub-group25-2026`;
  a nonexistent-user sign-in reached Auth and returned `invalid-credential`; a
  server-only Firestore read returned `permission-denied` as required by the
  closed bootstrap rules. No test users or documents were created. The normal
  app APK was restored afterwards. As of 3 December, only owner profile and
  experience access is enabled; other feature collections remain denied.
- iOS build is not verified on this machine.

Tests inject the initializer and repositories; they do not need credentials or
contact Firebase. The shared UI widget branch has its own independent tests.
