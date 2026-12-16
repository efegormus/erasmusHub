# Firestore access and indexes

| Path | Read | Create | Update | Delete |
| --- | --- | --- | --- | --- |
| `users/{uid}` | Signed in, including list | Owner | Owner | Owner |
| `users/{uid}/experiences/{id}` | Owner | Owner | Owner | Owner |
| `universities/{id}` | Signed in | Signed in, pending approval | Denied | Denied |
| `posts/{postId}` | Signed in | Own author ID | Author, known fields only | Author |
| `posts/{postId}/comments/{id}` | Signed in | Own author ID, existing post | Denied | Post owner with parent deletion |
| `reports/{id}` | Denied | Own reporter ID | Denied | Denied |
| `places/{placeId}` | Signed in | Own owner ID | Owner | Owner |
| `places/{placeId}/reviews/{uid}` | Signed in | Own UID and author ID | Reviewer | Reviewer or place owner with parent deletion |

Anonymous access and unspecified paths are denied. Signed-in users can read
**all profile fields including email and contact details**, even if Matches hides
the email address. Sign-up can still write the user's own profile before verification.

New universities require `createdBy` equal to the caller UID and `approved` set to
false alongside the existing validated fields. Approve manually in the console.
Clients must filter pending records from query results and treat a missing approval
field on legacy seeds as approved. Rules allow members to read both states.

Post edits preserve `authorId`, `universityId` and `createdAt`. University eligibility
is checked by the app. Count comments with an aggregate query on the subcollection.
Reports may include a string `comment` of at most 500 characters.

Each review uses the reviewer's UID as its ID. Include `authorId`, `author` (string),
`rating` (number from 0 through 5), `comment` (string up to 500 characters) and
`createdAt` (timestamp). Preserve the author ID and creation time on edits.
Firestore does not cascade deletes. Place owners must include other users' reviews
in the same delete batch as the place, just as post owners do for comments.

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
```

Onur publishes the rules once the client changes are coordinated.

Checks cover profile ownership, anonymous access, atomic mixed-owner
writes, university schema validation and immutability, post authorship/deletion,
comments, atomic comment cleanup, write-only reports, and closed nested paths.

Atomic rule lookup reference:
https://firebase.google.com/docs/reference/rules/rules.firestore.html#existsAfter
