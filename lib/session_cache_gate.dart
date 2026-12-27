import 'dart:async';

import 'package:flutter/material.dart';

import 'services/cache_service.dart';

/// Unmount repository listeners before releasing the native Firestore client.
/// FlutterFire recreates that client on the next access after termination.
class SessionCacheGate extends StatefulWidget {
  const SessionCacheGate({
    super.key,
    required this.accounts,
    required this.cache,
    required this.child,
  });

  final Stream<String?> accounts;
  final CacheService cache;
  final Widget child;

  @override
  State<SessionCacheGate> createState() => _SessionCacheGateState();
}

class _SessionCacheGateState extends State<SessionCacheGate> {
  late final StreamSubscription<void> _subscription;
  bool _ready = false;
  bool _failed = false;
  bool _started = false;
  String? _owner;
  String? _target;

  @override
  void initState() {
    super.initState();
    // Serialize rapid logout/login events so the second account waits for cleanup.
    _subscription = widget.accounts
        .distinct()
        .asyncMap(_switchAccount)
        .listen((_) {}, onError: (Object _) => _showFailure());
  }

  void _showFailure() {
    if (!mounted) return;
    setState(() {
      _ready = false;
      _failed = true;
    });
  }

  Future<void> _switchAccount(String? uid) async {
    if (!mounted) return;
    _target = uid;
    final changing = _started && _owner != null && _owner != uid;
    if (changing) {
      setState(() => _ready = false);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
    }
    await widget.cache.prepare(uid, startup: !_started);
    if (!mounted) return;
    _owner = uid;
    _started = true;
    setState(() {
      _failed = false;
      _ready = true;
    });
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_ready && !_failed) return widget.child;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: _failed
              ? FilledButton(
                  onPressed: () async {
                    setState(() => _failed = false);
                    try {
                      await _switchAccount(_target);
                    } catch (_) {
                      _showFailure();
                    }
                  },
                  child: const Text('Retry clearing local data'),
                )
              : const CircularProgressIndicator(),
        ),
      ),
    );
  }
}
