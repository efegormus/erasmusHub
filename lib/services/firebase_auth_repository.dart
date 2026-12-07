import 'package:firebase_auth/firebase_auth.dart';

import 'repositories/auth_repository.dart';

/// Firebase failures propagate to the caller for feature-specific error mapping.
class FirebaseAuthRepository implements AuthRepository {
  const FirebaseAuthRepository(this._auth);
  final FirebaseAuth _auth;

  static AuthSession? _session(User? user) => user == null
      ? null
      : AuthSession(
          uid: user.uid,
          email: user.email,
          emailVerified: user.emailVerified,
        );

  @override
  AuthSession? get currentSession => _session(_auth.currentUser);

  @override
  Stream<AuthSession?> sessionChanges() => _auth.userChanges().map(_session);

  @override
  Future<void> signIn({required String email, required String password}) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> sendPasswordReset(String email) =>
      _auth.sendPasswordResetEmail(email: email.trim());

  User get _requiredUser =>
      _auth.currentUser ?? (throw StateError('No authenticated user.'));

  @override
  Future<void> sendEmailVerification() => _requiredUser.sendEmailVerification();

  @override
  Future<void> refreshSession() => _requiredUser.reload();

  @override
  Future<void> reauthenticate(String password) async {
    final user = _requiredUser;
    final email = user.email;
    if (email == null) throw StateError('The account has no email address.');
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
  }

  @override
  Future<void> deleteAccount() => _requiredUser.delete();
}
