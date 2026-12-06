# Authentication routing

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
not replace them. Some screens, including email verification and account deletion,
still have prototype actions; this change does not implement those backends.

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
