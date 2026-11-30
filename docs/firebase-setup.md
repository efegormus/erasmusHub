# Firebase project setup

## Status

The Firebase Core, Authentication and Firestore packages are installed and
locked. **Cloud setup is pending project access**: this checkout does not yet
contain a generated `firebase_options.dart`, `google-services.json` or
`GoogleService-Info.plist`. No cloud Auth/Firestore activation is claimed.
Do not merge this setup as complete until the checklist below is satisfied.

## Complete configuration

1. Sign in with the project's Google account: `firebase login`.
2. Select/create the team's Firebase project in the Firebase console. Use the
   Spark plan unless the team explicitly approves billing. Enable Authentication
   → Email/Password. Create the default Cloud Firestore database in production
   mode; agree its permanent region with the team before creating it. Keep access
   denied until the separate security-rules task is reviewed.
3. Install FlutterFire CLI: `dart pub global activate flutterfire_cli`.
4. From the repo root run:

   ```sh
   ./scripts/configure_firebase.sh <firebase-project-id>
   ```

   This registers/configures Android (`com.example.erasmus_hub`) and iOS
   (`com.example.erasmusHub`), then verifies the generated client files agree.
5. Review and commit the generated client config and native project changes:
   `lib/firebase_options.dart`, `android/app/google-services.json`,
   `ios/Runner/GoogleService-Info.plist`, `firebase.json`, and any FlutterFire
   Gradle/Xcode integration updates. These are client identifiers, not Admin SDK
   credentials. Never commit service-account JSON, CLI tokens or account passwords.
6. Run `flutter analyze`, `flutter test`, and `flutter build apk --debug`.
   Verify Firebase initialization against this project before marking setup done.
   iOS runtime validation requires full Xcode.

The bootstrap/provider branch depends on this package setup. Feature screens
remain the in-memory prototype until their repositories and auth flows are wired.

References: [FlutterFire setup](https://firebase.google.com/docs/flutter/setup),
[Firebase CLI](https://firebase.google.com/docs/cli).
