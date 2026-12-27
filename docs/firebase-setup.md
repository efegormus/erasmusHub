# Firebase project setup

## Status

Configured project: `erasmushub-group25-2026` (ErasmusHub).

- Android app: `com.example.erasmus_hub`.
- iOS app: `com.example.erasmusHub`.
- Generated Dart options, Android JSON and iOS plist are committed.
- Email/password Authentication is enabled (password required).
- Default Cloud Firestore database: Standard / Native, `europe-west3`
  (Frankfurt), free tier enabled. No billing account was linked.
- The [repository rules](firestore-rules.md) allow signed-in accounts to read
  and list complete profiles, including email and exchange experiences. Only
  the owner may write the profile or its experiences. Sign-up can save a profile before email
  verification. Anonymous access is limited to university reads.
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

## Firestore release checks

Merging a PR does not publish rules. Onur handles the release. Compare the
active version in [Firestore Rules](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/security/rules)
with [firestore.rules](../firestore.rules) before and after publishing.

1. Run the [emulator suite](firestore-rules.md#validation-and-deployment).
2. Coordinate the university client release. The previous rules reject new
   approval fields and the new rules require them. New submissions must set
   `approved` to false and `createdBy` to the signed-in UID. Hide pending
   entries in the app and keep legacy entries without an approval field visible.
3. Publish from the reviewed revision using the command below. Confirm the
   active version includes profile reads for signed-in users, approval checks,
   review ownership, immutable post fields and report comment validation.


```sh
firebase deploy --only firestore:rules --project erasmushub-group25-2026
```

References: [FlutterFire setup](https://firebase.google.com/docs/flutter/setup),
[Firebase CLI](https://firebase.google.com/docs/cli).
