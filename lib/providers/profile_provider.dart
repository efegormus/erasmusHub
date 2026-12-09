import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/exchange_experience.dart';
import '../models/user_profile.dart';
import '../services/repositories/profile_repository.dart';

/// Holds the signed-in user's profile and its loading, empty and error states.
/// Screens read this provider and never talk to Firestore directly.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._repository);

  final ProfileRepository _repository;
  StreamSubscription<UserProfile?>? _subscription;
  String? _uid;
  UserProfile? _profile;
  bool _isLoading = false;
  Object? _error;
  bool _disposed = false;

  UserProfile? get profile => _profile;
  bool get isLoading => _isLoading;
  Object? get error => _error;

  /// Signed in, finished loading, but no profile document exists.
  bool get isEmpty =>
      _uid != null && !_isLoading && _error == null && _profile == null;

  /// Called whenever the signed-in user changes. Null means signed out.
  void bind(String? uid) {
    if (uid == _uid) return;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _uid = uid;
    _profile = null;
    _error = null;
    _isLoading = uid != null;
    if (uid != null) {
      try {
        _subscription = _repository
            .watchProfile(uid)
            .listen(
              (profile) {
                _profile = profile;
                _error = null;
                _isLoading = false;
                _notify();
              },
              onError: (Object error, StackTrace stack) {
                _error = error;
                _isLoading = false;
                _notify();
              },
            );
      } catch (error) {
        // A repository that fails to start must show an error, not crash.
        _error = error;
        _isLoading = false;
      }
    }
    // bind runs while the provider tree builds, so notify after the frame work.
    scheduleMicrotask(_notify);
  }

  /// Restarts the subscription after an error.
  void retry() {
    final uid = _uid;
    if (uid == null) return;
    _uid = null;
    bind(uid);
  }

  Future<void> save(UserProfile profile) => _repository.saveProfile(profile);

  /// Adds a new experience or overwrites the one with the same id.
  Future<void> saveExperience(ExchangeExperience experience) {
    final uid = _uid;
    if (uid == null) throw StateError('No signed-in user.');
    return _repository.saveExperience(uid, experience);
  }

  Future<void> deleteExperience(String experienceId) {
    final uid = _uid;
    if (uid == null) throw StateError('No signed-in user.');
    return _repository.deleteExperience(uid, experienceId);
  }

  Future<void> deleteProfile(String uid) => _repository.deleteProfile(uid);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    super.dispose();
  }
}
