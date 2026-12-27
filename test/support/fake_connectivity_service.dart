import 'dart:async';

import 'package:erasmus_hub/services/connectivity_service.dart';

class FakeConnectivityService implements ConnectivityService {
  FakeConnectivityService({this.online = true});

  bool online;
  final _events = StreamController<bool>.broadcast();

  @override
  Future<bool> get isOnline async => online;

  @override
  Stream<bool> get onChanged => _events.stream;

  void setOnline(bool value) {
    online = value;
    _events.add(value);
  }

  Future<void> dispose() => _events.close();
}
