import 'package:erasmus_hub/features/auth/auth_error_messages.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('known Firebase codes map to readable messages', () {
    expect(
      authErrorMessage(FirebaseAuthException(code: 'email-already-in-use')),
      contains('already registered'),
    );
    expect(
      authErrorMessage(FirebaseAuthException(code: 'invalid-credential')),
      contains('incorrect'),
    );
    expect(
      authErrorMessage(FirebaseAuthException(code: 'requires-recent-login')),
      contains('log in again'),
    );
    expect(
      authErrorMessage(FirebaseAuthException(code: 'network-request-failed')),
      contains('internet'),
    );
  });

  test('unknown errors fall back to a generic message', () {
    expect(authErrorMessage(StateError('x')), contains('Something went wrong'));
    expect(
      authErrorMessage(FirebaseAuthException(code: 'something-new')),
      contains('Something went wrong'),
    );
  });
}
