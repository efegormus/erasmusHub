import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/repositories/auth_repository.dart';

/// Owns exactly one repository subscription; UI widgets never own SDK streams.
class SessionProvider extends ChangeNotifier {
  SessionProvider(AuthRepository repository)
    : _session = repository.currentSession {
    _subscription = repository.sessionChanges().listen(
      (session) {
        if (_disposed) return;
        _session = session;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object error, StackTrace stack) {
        if (_disposed) return;
        _session = null;
        _isLoading = false;
        _error = error;
        notifyListeners();
      },
    );
  }

  late final StreamSubscription<AuthSession?> _subscription;
  AuthSession? _session;
  bool _isLoading = true;
  Object? _error;
  bool _disposed = false;

  AuthSession? get session => _session;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _session != null && _error == null;
  Object? get error => _error;

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
