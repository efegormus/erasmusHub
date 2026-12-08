# Theme preference

Profile includes a Dark mode switch, also available in empty/error states.
The first launch follows the operating system; switching explicitly selects light
or dark mode. PreferencesService uses SharedPreferencesAsync with the stable
`theme_mode` key and SettingsProvider restores it when the app starts. This is a
device preference and survives logout; it is not stored in the user's Firestore
profile. Missing or unknown stored values fall back to the system theme.

The switch waits for loading/writing to finish. Failed writes keep the previous
mode and show recoverable feedback. Providers ignore completion notifications
after disposal. App screens use the current color scheme for text and surfaces.

Tests cover service serialization, provider recreation, storage failures, disposal
during loading, and switching the actual app theme through Profile.

```sh
flutter test test/preferences_service_test.dart test/settings_provider_test.dart
```

The storage API follows the official package documentation:
https://pub.dev/packages/shared_preferences

## Home country integration

`AppProviders` exposes one `PreferencesService` instance. Both SettingsProvider
and feature providers should use `context.read<PreferencesService>()`.
`readHomeCountry()` returns `String?`; `writeHomeCountry(String?)` saves a trimmed
country, or removes the key for null/blank (All countries). The `home_country` key
is independent of `theme_mode`; fake preferences implement the same interface.
University filter wiring belongs to the university feature branch.
