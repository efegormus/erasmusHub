# Step 3 – Efe: Firebase infrastructure, routing and shared UI

## Contribution

I set up Firebase and FlutterFire configuration, initialized Firebase through
`main.dart` / `AppBootstrap`, and added the shared dependency structure in
`AppProviders` with repository interfaces and `SessionProvider`. I implemented
the authentication guard in `lib/core/router/app_router.dart`, including session
restoration and preventing access to protected pages after logout. I added
`PreferencesService` and `SettingsProvider` for persistent theme selection, the
Profile `ThemeSwitch`, and the shared country-preference API. I built
`LoadingView`, `EmptyView`, `ErrorView` and `showAppSnackBar`, and introduced the
provider-aware `test/support/pump_app.dart` helper and fake backend foundations.
I maintained and deployed `firestore.rules` and `firestore.indexes.json`, with
owner checks for profiles/posts/comments, validated university creation and
write-only reports, and verified these policies using
`scripts/test_firestore_rules.py`. I also resolved integration conflicts while
preserving the team's Firestore-backed profile and university flows.

## Screenshots

The existing screenshots below are in `docs/screenshots/` and were captured by
Mehmet for the university feature. They demonstrate my shared state widgets in
his Home screen; they are references, not screenshots I captured or a claim that
I implemented Home. No separate Efe captures have been added yet.

| State | Existing screenshot | What it demonstrates |
| --- | --- | --- |
| Loading | [home-loading.png](screenshots/home-loading.png) | Shared `LoadingView` while data is loading |
| List | [home-list.png](screenshots/home-list.png) | Loaded Home list, implemented by Mehmet |
| Empty | [home-empty.png](screenshots/home-empty.png) | Shared `EmptyView` when no results match |
| Error | [home-error.png](screenshots/home-error.png) | Shared `ErrorView`; historical capture before rules were published |

Router redirects, logout/back protection and theme persistence are covered by
automated tests. A still image alone cannot demonstrate those behaviors.
See [router-auth.md](router-auth.md), [theme-settings.md](theme-settings.md) and
[firestore-rules.md](firestore-rules.md) for implementation and validation details.
