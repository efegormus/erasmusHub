# Provider-aware widget tests

Use `test/support/pump_app.dart` for app/screen tests. It mounts the real
`AppProviders → ErasmusHubApp` tree with fresh fake Firebase clients and a
controllable AuthRepository. It does not call Firebase.initializeApp or use the
network. The SDK Fakes throw on unexpected SDK access, encouraging repository use.

```dart
import 'support/pump_app.dart';

final router = await pumpApp(tester, path: '/sign-up');
```

To control auth success, failure or verification:

```dart
final auth = FakeAuthRepository(
  actionError: FirebaseAuthException(code: 'email-already-in-use'),
);
addTearDown(auth.dispose); // custom repositories belong to the caller
await pumpApp(tester, authRepository: auth);
// Perform the UI interaction once that feature uses AuthRepository.
auth.actionError = null; // later calls succeed
```

`FakeAuthRepository(initialSession: ...)` starts signed in. `emitSession(...)`
simulates an external auth/verification update. The default is signed out.
Successful fake sign-in/sign-up emits UID `test-user`; the fake records `calls`,
`lastEmail` and `lastPassword` for assertions. It does not validate credentials or
auto-verify email. Tests explicitly choose errors and verification outcomes.

The helper accepts an optional custom `router` for isolated feature route tests
and `services` for client injection. It returns the router and disposes it,
unmounts the provider tree, and closes its default fake at teardown. Caller-supplied
repositories remain caller-owned. Every call gets fresh providers, even when a test
calls pumpApp twice. Keep viewport/text-scale/inset setup in the test. Use
`settle: false` when deliberately testing an endless loading state.

All existing app-level navigation, profile, posts, auth recovery, Home, Places,
Matches and overflow tests now use this helper. Pure widget tests keep their small
MaterialApp harnesses; startup tests deliberately exercise AppBootstrap separately.

This infrastructure does not change production Login/Sign-up behavior. Feature
owners can now integrate repository-based auth without ProviderNotFoundException
from the old provider-less harness. New Firestore repository implementations will
need corresponding fakes/providers when those features are integrated.
