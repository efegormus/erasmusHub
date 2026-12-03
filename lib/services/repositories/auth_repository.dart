/// Authentication identity, separate from the editable Firestore profile.
class AuthSession {
  const AuthSession({
    required this.uid,
    required this.email,
    required this.emailVerified,
  });

  final String uid;
  final String? email;
  final bool emailVerified;
}

abstract interface class AuthRepository {
  AuthSession? get currentSession;

  /// Includes sign-in/out and changes such as refreshed email verification.
  Stream<AuthSession?> sessionChanges();
  Future<void> signIn({required String email, required String password});
  Future<void> signUp({required String email, required String password});
  Future<void> signOut();
  Future<void> sendPasswordReset(String email);
  Future<void> sendEmailVerification();
  Future<void> refreshSession();
}
