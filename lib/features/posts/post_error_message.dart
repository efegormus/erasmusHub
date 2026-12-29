import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

/// What a failed post action tells the user: the connection when that is the
/// reason, otherwise [fallback].
String postErrorMessage(Object error, String fallback) {
  final offline =
      error is TimeoutException ||
      error is FirebaseException &&
          const {'unavailable', 'network-request-failed'}.contains(error.code);
  return offline ? 'No connection. Try again when you are online.' : fallback;
}
