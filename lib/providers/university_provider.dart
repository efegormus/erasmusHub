import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/university.dart';
import '../services/repositories/university_repository.dart';

/// University list for Home with its search text, country filter and
/// loading, empty and error states. Screens read this provider and never talk
/// to Firestore directly.
///
/// Universities waiting for approval are left out here, not by the query or the
/// rules: a rule cannot filter a list, it would reject the whole query.
class UniversityProvider extends ChangeNotifier {
  UniversityProvider(this._repository) {
    _subscribe();
  }

  final UniversityRepository _repository;
  String? _uid;
  bool _bound = false;

  /// False after sign-out; filter changes are then only stored.
  bool _active = true;
  StreamSubscription<List<University>>? _subscription;
  List<University> _universities = const [];

  /// The last complete list, without a search or country filter. It fills in
  /// for a query that fails, e.g. without a connection.
  List<University> _all = const [];
  String _query = '';
  String? _country;
  bool _isLoading = true;
  Object? _error;
  bool _disposed = false;

  List<University> get universities => _universities;
  String get query => _query;
  String? get country => _country;
  bool get isLoading => _isLoading;

  /// The last read failed. [universities] then holds the matching ones from
  /// the last complete list, if there was one.
  Object? get error => _error;

  /// Finished loading without an error, but nothing matches.
  bool get isEmpty => !_isLoading && _error == null && _universities.isEmpty;

  void setQuery(String query) {
    if (query.trim() == _query) return;
    _query = query.trim();
    _subscribe();
  }

  void setCountry(String? country) {
    if (country == _country) return;
    _country = country;
    _subscribe();
  }

  void retry() => _subscribe();

  /// Called whenever the signed-in user changes. Signing out stops the
  /// listener (it would only fail with permission-denied); signing in as
  /// someone else starts a fresh one instead of keeping an old error.
  void bindUser(String? uid) {
    if (_bound && uid == _uid) return;
    final first = !_bound;
    _bound = true;
    _uid = uid;
    // The constructor already started loading for the current account.
    if (first) return;
    _active = uid != null;
    // The old list may hold the previous user's unapproved universities.
    _universities = const [];
    _all = const [];
    if (uid == null) {
      unawaited(_subscription?.cancel());
      _subscription = null;
      _error = null;
      _isLoading = true;
    } else {
      _subscribe(notify: false);
    }
    // bindUser runs while the provider tree builds, so notify afterwards.
    scheduleMicrotask(_notify);
  }

  /// Sends a new university for approval and returns its ID. Errors, including
  /// [DuplicateUniversityException], are passed on so the screen can show them.
  Future<String> addUniversity({
    required String name,
    required String city,
    required String country,
  }) async {
    final uid = _uid;
    if (uid == null) throw StateError('Sign in to add a university.');
    return _repository.createUniversity(
      // Single spaces, so the security rule name_lower == name.lower() holds.
      University(
        id: '',
        name: name.trim().replaceAll(RegExp(r'\s+'), ' '),
        city: city.trim(),
        country: country,
      ),
      createdBy: uid,
    );
  }

  /// Every university the signed-in user may see (approved ones and their own
  /// pending ones) ordered by name, ignoring Home's search and filter.
  /// For pickers such as Add exchange; errors are passed on to the caller.
  Future<List<University>> loadAll() async {
    final completer = Completer<List<University>>();
    final subscription = _repository.watchUniversities().listen(
      (universities) {
        if (!completer.isCompleted) completer.complete(_visible(universities));
      },
      onError: (Object error, StackTrace stack) {
        if (!completer.isCompleted) completer.completeError(error, stack);
      },
    );
    try {
      return await completer.future;
    } finally {
      // Not awaited: the first answer is all this one-time load needs.
      unawaited(subscription.cancel());
    }
  }

  Future<University?> getUniversity(String id) => _repository.getUniversity(id);

  List<University> _visible(List<University> universities) =>
      universities.where((u) => u.isVisibleTo(_uid)).toList();

  void _fail(Object error) {
    _error = error;
    _isLoading = false;
    // Never leave the results of the previous search on screen.
    final prefix = University.normalizeName(_query);
    _universities = [
      for (final u in _all)
        if ((_country == null || u.country == _country) &&
            University.normalizeName(u.name).startsWith(prefix))
          u,
    ];
  }

  // Every search/filter change replaces the subscription, so a slow answer for
  // an old query can never overwrite the list for the current one.
  void _subscribe({bool notify = true}) {
    if (!_active) return;
    unawaited(_subscription?.cancel());
    _isLoading = true;
    _error = null;
    try {
      _subscription = _repository
          .watchUniversities(prefix: _query, country: _country)
          .listen(
            (universities) {
              _universities = _visible(universities);
              if (_query.isEmpty && _country == null) _all = _universities;
              _error = null;
              _isLoading = false;
              _notify();
            },
            onError: (Object error, StackTrace stack) {
              _fail(error);
              _notify();
            },
          );
    } catch (error) {
      // A repository that fails to start must show an error, not crash.
      _fail(error);
    }
    if (notify) _notify();
  }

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
