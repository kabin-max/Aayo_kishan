import 'package:flutter/foundation.dart';

class ApiConfig {
  ApiConfig(String url, {bool allowHttp = false})
    : base = Uri.parse(url.endsWith('/') ? url : '$url/') {
    final isHttp = base.scheme == 'http' && allowHttp;
    if (base.host.isEmpty || !(base.scheme == 'https' || isHttp)) {
      throw StateError('Set API_URL to an https address with --dart-define.');
    }
  }

  /// Reads `--dart-define=API_URL=...`. Outside release builds it defaults to
  /// this computer as seen from the Android emulator, and may use plain http.
  factory ApiConfig.fromEnvironment() {
    const url = String.fromEnvironment('API_URL');
    if (url.isEmpty && !kReleaseMode) {
      return ApiConfig('http://10.0.2.2:3000', allowHttp: true);
    }
    return ApiConfig(url, allowHttp: !kReleaseMode);
  }

  final Uri base;

  /// Accepts both full and server-relative photo addresses.
  Uri resolve(String url) => base.resolve(url);
}
