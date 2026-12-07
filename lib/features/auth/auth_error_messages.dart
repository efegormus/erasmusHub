import 'package:firebase_core/firebase_core.dart';

/// Turns Firebase Auth and Firestore failures into messages a student can act on.
String authErrorMessage(Object error) {
  if (error is FirebaseException) {
    switch (error.code) {
      case 'email-already-in-use':
        return 'This email is already registered. Try logging in.';
      case 'invalid-email':
        return 'Enter a valid email address.';
      case 'weak-password':
        return 'Choose a stronger password (at least 8 characters).';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
        return 'Email or password is incorrect.';
      case 'user-disabled':
        return 'This account has been disabled.';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a moment and try again.';
      case 'network-request-failed':
      case 'unavailable':
        return 'No internet connection. Check your network and try again.';
      case 'requires-recent-login':
        return 'For security, please log in again and try once more.';
      case 'permission-denied':
        return 'We could not save your data. Please try again later.';
    }
  }
  return 'Something went wrong. Please try again.';
}
