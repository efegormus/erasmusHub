import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/connectivity_service.dart';

class ConnectivityProvider extends ChangeNotifier with WidgetsBindingObserver {
  ConnectivityProvider(this._service) {
    WidgetsBinding.instance.addObserver(this);
    _subscription = _service.onChanged.listen(
      _update,
      onError: (Object _) {
        unawaited(_refresh());
      },
    );
    unawaited(_refresh());
  }

  final ConnectivityService _service;
  late final StreamSubscription<bool> _subscription;
  bool _online = true;
  bool get isOnline => _online;
  int _revision = 0;

  Future<void> _refresh() async {
    final revision = ++_revision;
    try {
      final online = await _service.isOnline;
      // A stream update or disposal supersedes a slow initial check.
      if (revision == _revision) _update(online);
    } on Exception {
      // Retain the last known state until the next network event.
    }
  }

  void _update(bool value) {
    _revision++;
    if (_online == value) return;
    _online = value;
    notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_refresh());
  }

  @override
  void dispose() {
    _revision++;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_subscription.cancel());
    super.dispose();
  }
}
