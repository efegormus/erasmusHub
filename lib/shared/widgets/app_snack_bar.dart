import 'package:flutter/material.dart';

/// Use from an event handler below a ScaffoldMessenger. Replaces stale feedback
/// immediately, while preserving optional actions such as Undo.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showAppSnackBar(
  BuildContext context, {
  required String message,
  bool isError = false,
  SnackBarAction? action,
  Duration duration = const Duration(seconds: 4),
}) {
  final messenger = ScaffoldMessenger.of(context);
  final colors = Theme.of(context).colorScheme;
  messenger.clearSnackBars();
  messenger.removeCurrentSnackBar();
  return messenger.showSnackBar(
    SnackBar(
      content: Text(
        message,
        style: isError ? TextStyle(color: colors.onErrorContainer) : null,
      ),
      backgroundColor: isError ? colors.errorContainer : null,
      action: action,
      duration: duration,
      persist: false,
    ),
  );
}
