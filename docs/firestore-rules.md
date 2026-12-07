# Profile and experience access

Authenticated users can create, read, update and delete `users/{their UID}` and
`users/{their UID}/experiences/{experience ID}`. Listing their own experiences is
allowed. Sign-up does not need to wait for email verification to create a profile.

Anonymous access, another user's data, listing all users, other subcollections,
and all posts/places access are denied. The catch-all false rule does
not override the explicit owner allow: matching Firestore allow rules are ORed.

This is the requested minimal unblock for sign-up. It intentionally does not add
field validation, cross-user matching queries, cascading deletion, or rules for
other feature collections. Deleting a parent document does not delete its children.

## Universities

Signed-in users can read and list `universities/{id}` and create a new document
with only `name`, `name_lower`, `city`, `country` and an optional `imageUrl`.
`name_lower` must equal `name.lower()` (the app trims the name and collapses
spaces before saving). Updates and deletes are denied, so an existing ID, which
the app derives from the normalized name, cannot be overwritten. Anonymous
access stays denied.

## Regression checks

Requires Firebase CLI, Python 3 and Java 21+ (Android Studio's bundled JBR works).
The test uses isolated Auth/Firestore emulators and a demo project; no real accounts
or production documents are created. It refuses non-local hosts or a non-demo ID.

```sh
firebase emulators:exec --only auth,firestore --project demo-erasmushub-rules \
  'python3 scripts/test_firestore_rules.py'
```

The checks exercise owner create/read/update/delete, experience listing, unverified
sign-up users, cross-account and anonymous denials, global users listing, and the
closed collections/deeper paths. No npm packages are required.

Deploy only these rules to the configured project:

```sh
firebase deploy --only firestore:rules --project erasmushub-group25-2026
```

## Index configuration

`firebase.json` tracks both `firestore.rules` and `firestore.indexes.json`.
`FirestoreProfileRepository` reads a user document by UID and the user's
experiences without filters or ordering, so it needs no composite index.
Home filters `universities` by `country` and orders by `name_lower` (optionally
with a `name_lower` prefix range), which needs the composite index
`country ASC, name_lower ASC`. Default automatic single-field indexing remains enabled.

Add a composite index alongside any future query that requires it. Do not open
posts, places, universities or cross-user profile access to work around an index
error; those collections still need their own agreed access policy.

The emulator regression suite also checks that a batch containing an allowed
owner write and a forbidden cross-account write fails atomically. Emulators do
not enforce production composite index requirements, so query/index compatibility
must also be checked when adding real Firestore queries.

To publish the tracked configuration after review:

```sh
firebase deploy --only firestore:rules,firestore:indexes --project erasmushub-group25-2026
```
