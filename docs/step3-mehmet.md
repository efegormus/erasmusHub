# Step 3 – Mehmet: universities, Home and University detail

## Contribution

I moved the university part of ErasmusHub from placeholder data to Cloud
Firestore. The `University` model got null-safe `fromMap`/`toMap` and stores a
`name_lower` field for prefix search. `FirestoreUniversityRepository`
implements the `UniversityRepository` interface on the `universities`
collection: name search runs as a `name_lower` range query, the country filter
as an equality filter, and adding a university checks `name_lower` and writes
in a transaction, so duplicate names are rejected even when two users add the
same name at once. `UniversityProvider` holds the Home list with its search
text, country, loading, empty and error states, and restarts when the
signed-in account changes. Home, Add university and University detail read
their data only through providers (`context.watch` / `context.read`) and use
the shared `LoadingView`, `EmptyView`, `ErrorView` and `showAppSnackBar`
widgets. University detail loads the document and that university's posts
through the `PostRepository` interface (a placeholder implementation until the
Firestore post repository is ready) and computes the category averages from
those posts. A seed entry point (`tool/seed_universities.dart`) adds 16 real
universities without storing any credentials. All Home and University tests
now run on fake repositories, and I added 24 tests for loading, empty and
error states, search, filtering, duplicates and averages.
Still open: saving the selected country with shared_preferences, which
waits for the PreferencesService branch to be merged.

## Screenshots

Taken on an Android tablet (2456×1600) against the real Firestore project.

| Home | |
| --- | --- |
| ![Loading](screenshots/home-loading.png) | ![Error](screenshots/home-error.png) |
| Loading | Error (before the rules were published) |
| ![List](screenshots/home-list.png) | ![Search and country](screenshots/home-search.png) |
| Universities from Firestore, by name | Country Sweden + search "upp" |
| ![No results](screenshots/home-empty.png) | |
| Empty state for a search with no results | |

| Add university | |
| --- | --- |
| ![Duplicate](screenshots/add-university-duplicate.png) | ![Added](screenshots/add-university-success.png) |
| Duplicate name rejected (field + SnackBar) | Saved, SnackBar on Home |

| University detail | |
| --- | --- |
| ![With posts](screenshots/detail-loaded.png) | ![No posts](screenshots/detail-empty.png) |
| Category averages and posts | Empty state for a new university |

The detail loading and error states are covered by widget tests: the
document loads in a fraction of a second and, once Home has listed it, is
served from the Firestore cache even offline.
