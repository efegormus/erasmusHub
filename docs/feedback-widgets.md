# Shared feedback widgets

Import each widget from `lib/shared/widgets/`.

- `LoadingView(message: 'Loading posts…')`: labelled progress indicator.
- `EmptyView(message: 'No posts yet', actionLabel: 'Write post', onAction: ...)`:
  optional icon/title and action. Existing `EmptyState` callers remain supported.
- `ErrorView(message: 'Could not load posts.', onRetry: reload)`: optional retry.
  Supply a user-facing message, not exception text or backend details.
- `showAppSnackBar(context, message: 'Saved')`: replaces stale feedback.
  Supports `isError`, `duration` and `SnackBarAction` (including Undo).
  Call it from an event handler under the app's ScaffoldMessenger.

Views can be Scaffold bodies or children of list/panel layouts. Content scrolls
when a short viewport or large accessibility text requires it. They do not own
network requests or retry state; the calling provider/screen owns those.

Run `flutter test test/feedback_widgets_test.dart` for accessibility, retry,
empty actions, small-layout and snackbar replacement/Undo checks.
