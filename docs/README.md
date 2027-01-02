# Development guide

The Flutter app lives at the repository root. Android and iOS scaffolds are included.
Created and checked with Flutter 3.47.6 / Dart 3.13.5.

## Run and check

```sh
flutter pub get
flutter run
flutter analyze
flutter test
```

Commit `pubspec.lock` for reproducible application dependencies.

## Clone behind a proxy

Some networks and automation environments inspect HTTPS with their own
certificate authority. Git then stops with `self-signed certificate in
certificate chain` or `server certificate verification failed`. The repository
is public, so this is not an access problem. Get the CA certificate (PEM) from
whoever runs the network or environment and pass it when cloning:

```sh
git clone --config http.sslCAInfo=/path/to/ca.pem https://github.com/efegormus/erasmusHub.git
```

Git saves the setting in the clone, so fetch and push use it too. Do not set
`http.sslVerify=false` or `GIT_SSL_NO_VERIFY`; they turn off the certificate check.

## Structure

- `lib/app.dart`: application configuration.
- `lib/core/router/app_router.dart`: go_router configuration; `/login` is the initial screen; `/` opens the Home scaffold. See [navigation](navigation.md).
- `lib/core/theme/`: shared colors, Poppins text styles, spacing and light and dark themes.
- `lib/core/utils/validators.dart`: reusable form validators.
- `lib/providers/` and `lib/services/` connect screens to repositories.
- `lib/features/`: feature screens.
- `assets/images/`: bundled images, including the logo extracted from the supplied Step 2.1 PDF.
- `assets/fonts/`: Poppins regular, medium, semibold and bold with their OFL license.

Poppins is bundled locally and requires no runtime download. Source:
https://github.com/google/fonts/tree/main/ofl/poppins

## Validators

Use `Validators.required`, `Validators.universityEmail`, or
`Validators.minLength(8)` as a `TextFormField.validator`. Valid input returns null;
invalid input returns an English error message, matching the app language.
`minLength` counts Unicode code points and preserves spaces; combine with
`required` when whitespace-only values must also be rejected.

`universityEmail` accepts `.edu` and `.edu.tr` domains including subdomains,
matching the Step 2.1 PDF. This is an initial suffix heuristic, not a complete global
university directory or email ownership check. Institutions using other domains
will require an approved domain list in a later authentication implementation.

## Check tags and releases

Some GitHub connectors cannot read the tags endpoint. These read-only commands
work without a GitHub login:

```sh
git ls-remote --tags https://github.com/efegormus/erasmusHub.git
curl -fsS https://api.github.com/repos/efegormus/erasmusHub/releases
```

The first lists each tag with its commit, the second lists published releases.
Draft releases are visible only to accounts with push access, and GitHub can
create the tag of a draft only when it is published, so check the tag again
after publishing.

See the [project README](../README.md) for Firebase setup and the full directory guide.
