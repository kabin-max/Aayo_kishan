import 'package:connectivity_plus/connectivity_plus.dart';

/// Whether the phone has a network. It can still be without real internet, so
/// use this for the banner and to start retries, never to skip a request.
abstract interface class NetworkStatus {
  Future<bool> isOnline();
  Stream<bool> get changes;
}

class DeviceNetworkStatus implements NetworkStatus {
  bool _online(List<ConnectivityResult> results) =>
      results.any((r) => r != ConnectivityResult.none);

  @override
  Future<bool> isOnline() async =>
      _online(await Connectivity().checkConnectivity());

  @override
  Stream<bool> get changes =>
      Connectivity().onConnectivityChanged.map(_online).distinct();
}
