import 'repositories/auth_repository.dart';
import 'repositories/place_repository.dart';
import 'repositories/post_repository.dart';
import 'repositories/profile_repository.dart';

/// Thrown when the user's data could not be removed. The Auth account is
/// still there then, so the user can try again. [cause] is the original
/// error (for example a Firestore "unavailable" when there is no network).
class AccountDataException implements Exception {
  const AccountDataException(this.cause);
  final Object cause;

  @override
  String toString() => 'AccountDataException: $cause';
}

/// Deletes an account together with everything the user wrote.
///
/// The order matters: the password is checked first, then the posts and
/// comments, the places and reviews and the profile are removed while the
/// user is still signed in, and the Auth account goes last. If any data step
/// fails nothing after it runs, so the user keeps a working account and can
/// try again; every step can safely be repeated.
class AccountDeletionService {
  const AccountDeletionService({
    required this.auth,
    required this.profiles,
    required this.posts,
    required this.places,
    this.timeout = const Duration(seconds: 60),
  });

  final AuthRepository auth;
  final ProfileRepository profiles;
  final PostRepository posts;
  final PlaceRepository places;

  /// How long the data cleanup may take before it counts as a failure, so
  /// the screen never waits forever without a connection.
  final Duration timeout;

  Future<void> deleteAccount({
    required String uid,
    required String password,
  }) async {
    await auth.reauthenticate(password);
    try {
      await _deleteData(uid).timeout(timeout);
    } catch (error) {
      throw AccountDataException(error);
    }
    await auth.deleteAccount();
  }

  Future<void> _deleteData(String uid) async {
    await posts.deleteUserContent(uid);
    await places.deleteUserContent(uid);
    await profiles.deleteProfile(uid);
  }
}
