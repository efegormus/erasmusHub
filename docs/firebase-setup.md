# Firebase project setup

## Status

Configured project: `erasmushub-group25-2026` (ErasmusHub).

- Android app: `com.example.erasmus_hub`.
- iOS app: `com.example.erasmusHub`.
- Generated Dart options, Android JSON and iOS plist are committed.
- Email/password Authentication is enabled (password required).
- Default Cloud Firestore database: Standard / Native, `europe-west3`
  (Frankfurt), free tier enabled. No billing account was linked.
- `firestore.rules` allows authenticated users to read/write only their own
  `users/{uid}` document and `users/{uid}/experiences/{id}` documents.
  Universities, posts, comments and reports have their own policies documented
  in `firestore-rules.md`. Anonymous access remains denied. Email verification is
  not required, so sign-up can save a profile.
- `AppBootstrap` initializes Firebase before the provider tree is built.

## Reproduce client configuration

1. Sign in with an account granted access to the project: `firebase login`.
2. Use the existing project `erasmushub-group25-2026`; do not create a second
   project or database. The configured database region is permanent.
3. Install FlutterFire CLI: `dart pub global activate flutterfire_cli`.
4. From the repo root run:

   ```sh
   ./scripts/configure_firebase.sh erasmushub-group25-2026
   ```

   This registers/configures Android (`com.example.erasmus_hub`) and iOS
   (`com.example.erasmusHub`), then verifies the generated client files agree.
5. Review and commit the generated client config and native project changes:
   `lib/firebase_options.dart`, `android/app/google-services.json`,
   `ios/Runner/GoogleService-Info.plist`, `firebase.json`, and any FlutterFire
   Gradle/Xcode integration updates. These are client identifiers, not Admin SDK
   credentials. Never commit service-account JSON, CLI tokens or account passwords.
6. Run `flutter analyze`, `flutter test`, and `flutter build apk --debug`.
   iOS runtime validation requires full Xcode.

To deploy the checked-in rules:

```sh
firebase deploy --only firestore:rules --project erasmushub-group25-2026
```

References: [FlutterFire setup](https://firebase.google.com/docs/flutter/setup),
[Firebase CLI](https://firebase.google.com/docs/cli).
