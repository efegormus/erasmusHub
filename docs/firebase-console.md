# Firebase Console evidence for the Step 3 report

Project `erasmushub-group25-2026` · default Firestore database

## Authentication

[Sign-in method](https://console.firebase.google.com/project/erasmushub-group25-2026/authentication/providers) shows that Email/Password is enabled.

![Email and password sign-in enabled](screenshots/firebase-auth.png)

## Firestore collections

[Firestore Data](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/data/~2Funiversities~2Fbarcelona) shows the `universities` and `users` collections. The selected University of Barcelona document illustrates the university fields without exposing personal profiles.

![Firestore collections and University of Barcelona document](screenshots/firebase-collections.png)

## Published security rules

[Firestore Rules](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/security/rules) restricts access to each user document and its experiences to the signed-in owner.

![Published Firestore rules showing ownership checks](screenshots/firebase-rules.png)

## API verification

The deployed rules matched [firestore.rules](../firestore.rules) byte for byte
at the time of verification (SHA-256 `a9b556ae74366ea40ccaa71ab83a2c21d76d37690a00cb8ba2b1bdb50ca1db58`).

All three [composite indexes](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/indexes)
were ready. Posts support author or university filtering with newest posts
first. Universities support country filtering with ascending normalized names.
Index definitions do not imply that a collection contains documents.
