import 'package:connectivity_plus/connectivity_plus.dart';

/// Reports network interfaces. A connected network can still be offline.
class ConnectivityService {
  final _client = Connectivity();

  static bool _connected(List<ConnectivityResult> interfaces) =>
      interfaces.any((type) => type != ConnectivityResult.none);

  Future<bool> get isOnline async =>
      _connected(await _client.checkConnectivity());

  Stream<bool> get onChanged =>
      _client.onConnectivityChanged.map(_connected).distinct();
}
