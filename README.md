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

- **User Authentication:** Registration, login, and email verification.
- **Student Profiles:** Home university, host university, department, exchange term, exchange status, and optional contact links.
- **University & City Search:** Browse universities and cities by country, city, or university name. Users can add a university that is missing from the list.
- **Experience Sharing:** Publish exchange experiences, course information, tips, and recommendations.
- **Ratings & Reviews:** Rate cost of living, course difficulty, professors, housing, safety, and social life on a 1–5 star scale.
- **Comments:** Discuss experiences and ask questions under student posts.
- **Places & City Ratings:** Discover, add, and rate useful places in exchange destinations.
- **Student Matching:** Find returned exchange students from the same host university and department.

## 🚀 Optional Features

The following features may be implemented if time permits:

- Interactive map of rated places
- Moderated WhatsApp group links
- Photo uploads
- Course equivalence tables
- Bookmarks
- Push notifications
- In-app messaging
- University email domain verification

## 🛠️ Technology Stack

| Technology | Purpose |
|------------|---------|
| Flutter | Cross-platform mobile application development |
| Dart | Application programming language |
| Firebase Authentication | User authentication and email verification |
| Cloud Firestore | Cloud-based data storage |
| Git & GitHub | Version control and team collaboration |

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
   The test account is given in the Step 3 PDF and is not stored in this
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
flutter build apk --debug
```

For access rules, install the Firebase CLI, Java 21+ and Python 3. The following
command uses an isolated demo project and local Auth and Firestore emulators.

```sh
firebase emulators:exec --only auth,firestore --project demo-erasmushub-rules 'python3 scripts/test_firestore_rules.py'
```

## Data and access

Firebase Auth handles sign-in and registration. Firestore stores profiles
and exchange experiences, universities, posts, comments, reports and places. The
[router guard](docs/router-auth.md) checks session state. Firestore rules enforce
ownership independently. Reports are write-only for clients. Theme preferences
and the Places city and category filter are stored locally with Shared
Preferences (theme, Home country filter, Places city and category). New
universities are saved with `approved: false` and the creator's user ID; the
team approves them in the Firebase console by setting `approved` to `true`. See
the [test helper](docs/widget-test-helper.md) for offline
screen tests.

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
**Step 3 Coordinator:** Onur Utku Batmaz

## Project status

Step 3 integrates Firebase services and provider-backed screens. The feature
list above describes the project scope. Places are stored in Firestore; run
`flutter run -t tool/seed_places.dart` once while signed in to add demo places.
Signed-in users can read and list full profiles, including email and contact
fields, even when the UI hides email. Signed-in users can also read exchange
experiences. Only the owner may edit the profile or its experiences. See [Firestore permissions](docs/firestore-rules.md).

## 📚 Course Information

- **Course:** CS310 – Mobile Application Development
- **University:** Sabancı University
- **Semester:** Fall 2026
- **Project:** ErasmusHub
- **Group:** 25
