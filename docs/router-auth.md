# Authentication routing

## Efe's contribution

I connected `createAppRouter` in `lib/core/router/app_router.dart` to
`SessionProvider` and made `ErasmusHubApp` own the router lifecycle. Protected
deep links wait for session restoration, and signed-out users are redirected to
login, including after logout or navigation through an old URL. I updated
`test/support/pump_app.dart` to exercise the real guard with fake repositories
and added `test/router_auth_guard_test.dart` for protected routes, restoration,
logout and back-navigation checks. See [my Step 3 note](step3-efe.md) for the
rest of my contribution and screenshot references.

The app owns a GoRouter bound to SessionProvider. Auth stream changes refresh its
redirect logic, so logout or a session error blocks protected deep links and
navigation through an old URL. Protected screens are replaced by login after
logout, including when a form is pushed above a shell tab.

While the initial session is loading, a protected deep link shows a loading page.
After restoration, its path and query parameters are preserved. Failed or empty
restoration goes to login. The loading route accepts only local paths.

Public routes: login, password recovery, both signup steps, email verification,
and Add university (linked from signup before the account exists). All other
routes require an authenticated session. This is an authentication guard, not an
email-verification gate; existing signup and verification UI flows are retained.
Already-authenticated users can still visit login explicitly.

Firestore rules remain the server-side access boundary. Client-side redirects do
not replace them. The guard does not implement email verification or account deletion; those
actions belong to their feature screens and repositories.

## Tests

`pumpApp` uses the real guard. By default it supplies a signed-in fake for protected
screen tests and a signed-out fake for public screens. Pass `FakeAuthRepository()`
explicitly to test unauthorized access. Custom routers remain caller-supplied for
isolated navigation fixtures.

```sh
flutter test test/router_auth_guard_test.dart test/login_logout_test.dart
flutter test
```

Coverage includes every protected route, cold-start restoration, failed
restoration, logout with a pushed form, system back, stale URLs, and verification
UI attempts without an authenticated session.
