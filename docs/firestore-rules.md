# Firestore access and indexes

| Path | Read | Create | Update | Delete |
| --- | --- | --- | --- | --- |
| `users/{uid}` | Signed in, including list | Owner | Owner | Owner |
| `users/{uid}/experiences/{id}` | Signed in, including collection group queries | Owner | Owner | Owner |
| `universities/{id}` | Everyone (the sign-up home university list loads before the account exists) | Signed in, pending approval | Denied | Denied |
| `posts/{postId}` | Signed in | Own author ID | Author, known fields only | Author |
| `posts/{postId}/comments/{id}` | Signed in | Own author ID, existing post | Denied | Comment author or post owner with parent deletion |
| `reports/{id}` | Denied | Own reporter ID | Denied | Denied |
| `places/{placeId}` | Signed in | Own owner ID, with the creator's review in the same batch | Owner (details only); anyone for `ratingCount`/`ratingTotal` together with their own review | Owner |
| `places/{placeId}/reviews/{uid}` | Signed in | Own UID and author ID, place numbers move by this rating | Reviewer, place numbers move by the change | Reviewer (place numbers move back) or place owner with parent deletion |

Anonymous access is denied except for reading `universities`; unspecified paths are denied. Signed-in users can read
**all profile fields including email and contact details**, even if Matches hides
the email address. Sign-up can still write the user's own profile before verification.

New universities require `createdBy` equal to the caller UID and `approved` set to
false alongside the existing validated fields. Approve manually in the console.
Clients must filter pending records from query results and treat a missing approval
field on legacy seeds as approved. Rules allow members to read both states.

Post edits preserve `authorId`, `universityId` and `createdAt`. University eligibility
is checked by the app. Count comments with an aggregate query on the subcollection.
Reports may include a string `comment` of at most 500 characters.

Each review uses the reviewer's UID as its ID, so every student has one review
per place. Include `authorId`, `author` (string), `rating` (whole number 1–5),
`comment` (string up to 500 characters), `createdAt` and `updatedAt` (server
time). Preserve `createdAt` on edits. A single rating is always a whole number;
only an average of several reviews has decimals.

Places keep `ratingCount` and `ratingTotal` (sum of the review ratings) so the
list can show averages and sort by "Top rated" without reading every review. A
review write and the place's numbers must change together in one batch or
transaction; the rules compare the place before and after with `get` and
`getAfter`. Other users may change only those two place fields. A new place
needs its creator's review in the same batch and cannot carry the old `rating`
or `imageUrl` fields; places saved before reviews keep them and the app shows
the old rating and comment as the creator's review. The creator's first saved
review removes the old `rating` in the same transaction; only the owner may
remove it and nobody may set it.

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
