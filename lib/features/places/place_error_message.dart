import 'dart:async';

import 'package:firebase_core/firebase_core.dart';

/// The message for a place or review that could not be saved. A lost
/// connection gets its own text; every other problem uses [fallback].
String placeErrorMessage(Object error, {required String fallback}) {
  final offline =
      error is TimeoutException ||
      error is FirebaseException &&
          const {'unavailable', 'network-request-failed'}.contains(error.code);
  return offline ? 'No connection. Try again when you are online.' : fallback;
}
