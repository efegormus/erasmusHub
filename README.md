# ErasmusHub 🌍

### CS310 – Mobile Application Development
**Group 25 | Fall 2026**

## 📱 About the Project

ErasmusHub is a Flutter-based mobile application designed to connect university students who are planning to participate in Erasmus+ or bilateral exchange programs with students who have already completed an exchange experience.

The application provides a centralized platform where students can share experiences, explore universities and cities, review courses, discover useful places, and connect with former exchange students.

## 🎯 Problem & Solution

Students preparing for an exchange program often struggle to find reliable, first-hand information about their destination universities, accommodation, living expenses, and academic life.

Due to data privacy regulations, universities cannot freely share the contact information of previous exchange students. As a result, students often rely on scattered social media groups and personal connections.

**ErasmusHub aims to solve this problem** by providing a searchable, student-driven platform where exchange experiences, university ratings, and practical advice can be shared in one place without requiring personal data from universities.

## ✨ Core Features

- **User Authentication:** Registration, login, email verification, and account deletion together with the student's own content.
- **Student Profiles:** Home university, host university, department, exchange term, exchange status, and optional contact links.
- **University & City Search:** Browse universities and cities by country, city, or university name. Users can add a university that is missing from the list, also during sign-up; others see it after it is approved.
- **Experience Sharing:** Publish exchange experiences, course information, tips, and recommendations.
- **Ratings & Reviews:** Rate cost of living, course difficulty, professors, housing, safety, and social life on a 1–5 star scale.
- **Comments:** Discuss experiences and ask questions under student posts.
- **Places & City Ratings:** Discover, add, and rate useful places in exchange destinations.
- **Student Matching:** Find students who are going to a university, have returned from it, or have it as their home university.
- **Offline Use:** Lists that were loaded before stay visible without a connection.

## 🛠️ Technology Stack

| Technology | Purpose |
|------------|---------|
| Flutter | Cross-platform mobile application development |
| Dart | Application programming language |
| Firebase Authentication | User authentication and email verification |
| Cloud Firestore | Cloud-based data storage and the offline cache |
| Provider | State management and dependency injection |
| go_router | Navigation and the login guard |
| Shared Preferences | Settings saved on the device |
| connectivity_plus | Detecting a lost connection |
| Git & GitHub | Version control and team collaboration |

## Download

The Android APK is attached to the
[v1.0 release](https://github.com/efegormus/erasmusHub/releases/tag/v1.0). It
is a release build signed with the debug key.

## Run locally

Use Flutter **3.47.6 stable** with Dart **3.13.5** and the committed
`pubspec.lock`. Run these commands from the repository root.

1. Install the Android SDK and start an emulator in Android Studio, or connect
   a phone. For iOS use macOS with full Xcode and a simulator or configured device.
2. Check the toolchain and fetch packages.

   ```sh
   flutter doctor -v
   flutter pub get
   flutter devices
   ```

3. With one device running, use `flutter run`. With several, pass its ID,
   for example `flutter run -d emulator-5554`. Android and iOS are configured.
4. Sign in with the project test account or register with a university email
   (`.edu` or `.edu.tr`; the e-mail address must be verified before Home opens).
   The test account is given in the Step 5 PDF and is not stored in this
   repository. The default build connects to the shared Firebase project. Writes
   persist there. Offline widget tests use injected repositories.

## Firebase setup

The team project is `erasmushub-group25-2026`. Its client configuration is
committed. A normal checkout can run without Firebase CLI login or reseeding.
Check the Android JSON, iOS plist and Dart options with

```sh
python3 scripts/check_firebase_config.py erasmushub-group25-2026
```

For maintainers configuring a project from scratch

1. In Firebase Console enable Authentication → Sign-in method → Email/Password.
   Create the default Cloud Firestore database in Native mode with restricted
   access. The team database is in `europe-west3`.
2. Install the Firebase CLI, run `firebase login`, then
   `dart pub global activate flutterfire_cli`. Set `PROJECT_ID` to the target ID.
3. Run `bash scripts/configure_firebase.sh "$PROJECT_ID"`. This configures
   Android (`com.example.erasmus_hub`) and iOS (`com.example.erasmusHub`).
   Review the generated files before committing. Keep service account keys,
   tokens and passwords out of Git.
4. Test the rules locally, then publish reviewed changes with
   `firebase deploy --only firestore:rules,firestore:indexes --project "$PROJECT_ID"`.
   Check that composite indexes are ready before testing filtered queries.

See [Firebase configuration](docs/firebase-setup.md) and
[collection access and indexes](docs/firestore-rules.md).

## Project layout

| Path | Contents |
| --- | --- |
| `lib/main.dart`, `lib/app_bootstrap.dart`, `lib/app.dart` | Firebase startup, retry, theme and router |
| `lib/core/` | Routes, theme, shared reference data and validators |
| `lib/features/` | Auth, Home, posts, profile, places and matches |
| `lib/shared/` | Common widgets and fallback screens |
| `lib/models/` | Domain objects and Firestore mappings |
| `lib/providers/` | Dependency injection, session and feature state |
| `lib/services/` | Repository contracts, Firebase implementations and preferences |
| `android/`, `ios/`, `assets/` | Platform clients, fonts and images |
| `test/`, `test/support/` | Unit and widget tests, fake repositories and pumpApp |
| `scripts/`, `tool/`, `docs/` | Configuration checks, emulator tests, university seed tool and notes |

## Checks

```sh
flutter analyze
flutter test
flutter build apk --release
```

The tests use fake repositories and need no connection or Firebase account. The
release APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

For access rules, install the Firebase CLI, Java 21+ and Python 3. The following
command uses an isolated demo project and local Auth and Firestore emulators.

```sh
firebase emulators:exec --only auth,firestore --project demo-erasmushub-rules 'python3 scripts/test_firestore_rules.py'
```

## Data and access

Firebase Auth handles sign-in and registration. Firestore stores profiles
and exchange experiences, universities, posts, comments, reports and places. The
[router guard](docs/router-auth.md) checks session state. Firestore rules enforce
ownership independently. Reports are write-only for clients. New
universities are saved with `approved: false` and the creator's user ID; the
team approves them in the Firebase console by setting `approved` to `true`. See
the [test helper](docs/widget-test-helper.md) for offline
screen tests. To add demo places, run
`flutter run -t tool/seed_places.dart` once while signed in.

## Saved data and offline use

- **Settings:** Shared Preferences keeps the theme, the last open tab and the
  Places city and category. Missing or invalid values fall back to a default.
- **Lists:** Firestore's offline persistence keeps universities, posts, places,
  matches and profiles that were loaded before.
- **Without a connection:** a banner on every tab says that the data may be out of
  date. The lists refresh when the connection is back.
- **Changes made offline:** posts, comments, new places and profile edits are saved
  on the device and sent later. Actions that need the server, such as place
  reviews, adding a university or deleting the account, show a message instead
  of loading forever.
- **Logout:** the cached data, the last tab and the Places filter are cleared, so
  the next student on the device does not see them. The theme is kept. Changes
  that were not sent yet block the logout until the connection is back, so they
  are not lost.

Deleting an account removes the profile, posts, comments, places and place
reviews of the student. Universities they added stay in the list, because other
students may already use them.

## 👥 Development Team

**Sabancı University – CS310 – Group 25**

| Team Member | Student ID | Responsibility |
|-------------|------------|----------------|
| Onur Utku Batmaz | 34507 | Sign up, login, e-mail verification, profiles and exchange experiences, Matches, contact links |
| Mehmet Eren Adıyaman | 33953 | Universities, Home search and filters, Add university and approval, University detail |
| İbrahim Halil Aydın | 35714 | Posts, comments, ratings, reports, My posts |
| Rümeysa Şahin | 34069 | Places, place reviews |
| Efe Görmüş | 34417 | Firebase setup, Firestore rules, navigation, shared UI, tests |

**Step 1 Coordinator:** Onur Utku Batmaz
**Step 2 Coordinator:** Onur Utku Batmaz
**Step 3 Coordinator:** Onur Utku Batmaz
**Step 4 Coordinator:** İbrahim Halil Aydın
**Step 5 Coordinator:** Onur Utku Batmaz

## Known issues

- The home university cannot be changed after sign-up.
- If an added university is not approved, its name still stays on the profile of
  the student who added it.
- An exchange in a future term can be saved as Returned; the form does not compare
  the term with the status.
- Signed-in students can read full profiles, including the email address, through
  the Firestore rules, even though the app does not show the email. See
  [Firestore permissions](docs/firestore-rules.md).
- Matches and the post lists are loaded completely, without paging, and deleting
  an account checks every post and place. This is fine for the current data but
  would be slow with many students.

## Future work

- Paging for Matches and the post lists
- Account deletion on the server with Cloud Functions
- An admin screen for approving universities
- Photo uploads, bookmarks, push notifications and in-app messaging
- An interactive map of rated places

## 📚 Course Information

- **Course:** CS310 – Mobile Application Development
- **University:** Sabancı University
- **Semester:** Fall 2026
- **Project:** ErasmusHub
- **Group:** 25
