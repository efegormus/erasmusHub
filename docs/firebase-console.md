# Firebase Console evidence for the Step 3 report

Project `erasmushub-group25-2026` · default Firestore database

The checks below used the live Firebase APIs. Console screenshots are still
pending. For the report, save the following captures under `docs/screenshots/`.
Keep the project name visible and crop out account details, user IDs and
document values containing personal information.

| Capture | Console view and suggested caption |
| --- | --- |
| `firebase-auth.png` | [Authentication → Sign-in method](https://console.firebase.google.com/project/erasmushub-group25-2026/authentication/providers) shows Email/Password enabled. |
| `firebase-collections.png` | [Firestore → Data](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/data) shows the root collections. The API returned `universities` and `users` at the time of the check. Select universities to avoid exposing private profiles. |
| `firebase-rules.png` | [Firestore → Rules](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/rules) shows the published ownership checks for user documents and experiences. |

The deployed rules matched [firestore.rules](../firestore.rules) byte for byte
at the time of verification (SHA-256 `a9b556ae74366ea40ccaa71ab83a2c21d76d37690a00cb8ba2b1bdb50ca1db58`).

All three [composite indexes](https://console.firebase.google.com/project/erasmushub-group25-2026/firestore/databases/-default-/indexes)
were ready. Posts support author or university filtering with newest posts
first. Universities support country filtering with ascending normalized names.
Index definitions do not imply that a collection contains documents.
