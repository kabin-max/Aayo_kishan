import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';
import '../../../core/limits.dart';

/// Tells the server where to send this phone's notifications.
class DeviceTokensRepository {
  const DeviceTokensRepository(this._api);

  final ApiClient _api;

  Future<void> register(String token) async {
    Limits.check(token.isNotEmpty && token.length <= Limits.pushTokenLength);
    await _api.run(
      'PUT',
      'v1/device-tokens',
      body: {
        'token': token,
        'platform': defaultTargetPlatform == TargetPlatform.iOS
            ? 'ios'
            : 'android',
      },
    );
  }
}
