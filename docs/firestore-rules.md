# Firestore access and indexes

| Path | Read | Create | Update | Delete |
| --- | --- | --- | --- | --- |
| `users/{uid}` and its `experiences/{id}` | Owner | Owner | Owner | Owner |
| `universities/{id}` | Signed in | Signed in, validated fields | Denied | Denied |
| `posts/{postId}` | Signed in | `authorId` equals caller UID | Denied | Post author |
| `posts/{postId}/comments/{id}` | Signed in | `authorId` equals caller UID and parent exists | Denied | Post author, only with parent deletion in the same batch |
| `reports/{id}` | Denied | `reporterId` equals caller UID | Denied | Denied |

Anonymous access, global users listing, places, unspecified collections and
additional nested paths remain denied. Signup does not need email verification
to create the owner's profile. A catch-all false rule does not override an
explicit allow; matching Firestore allow rules are ORed.

Universities accept only `name`, `name_lower`, `city`, `country`, and optional
`imageUrl`. Name must contain 2–100 characters, `name_lower` must
match `name.lower()`, city/country must be nonempty strings, and `imageUrl`, when
present, must be a string. These preserve the validation already published in
the Firebase console. This matches the university
repository's normalization and immutable document creation flow.

The post repository deletes comments and their parent post in one batch. The
comment deletion rule checks the parent's current author and requires the parent
to be absent after the batch. Standalone comment deletion is denied, including
for the comment's author. Parent deletion alone does not cascade in Firestore;
clients must use the repository cleanup flow. Large batches and concurrent new
comments still require a server-side deletion design if those cases are needed.

Reports are client write-only; moderation reads require a trusted server/Admin
SDK. No report payload schema beyond reporter ownership is imposed yet.

## Indexes

`firebase.json` tracks both `firestore.rules` and `firestore.indexes.json`:

- Universities: `country ASC`, `name_lower ASC` (country filter + prefix search).
- Posts: `universityId ASC`, `createdAt DESC`.
- Posts: `authorId ASC`, `createdAt DESC`.

Default single-field indexing remains enabled. The current UI uses one post
filter at a time; combining author and university filters would need a separate
index. Emulators do not enforce composite indexes: verify cloud indexes are READY
before relying on filtered production queries.

## Validation and deployment

Requires Firebase CLI, Python 3 and Java 21+ (Android Studio's JBR works).
The suite uses isolated Auth/Firestore emulators and a demo project; it refuses
non-local hosts or a non-demo ID. It creates no real accounts or production data.

```sh
firebase emulators:exec --only auth,firestore --project demo-erasmushub-rules \
  'python3 scripts/test_firestore_rules.py'
firebase deploy --only firestore:rules,firestore:indexes --project erasmushub-group25-2026
```

Checks cover profile ownership, anonymous/cross-user denial, atomic mixed-owner
writes, university schema validation and immutability, post authorship/deletion,
comments, atomic comment cleanup, write-only reports, and closed nested paths.

Atomic rule lookup reference:
https://firebase.google.com/docs/reference/rules/rules.firestore.html#existsAfter
