import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import 'coarse_location.dart';

/// Where the farmer stands when marking the pickup point. Unlike
/// [CoarseLocation] it is exact: the server shows it only to a buyer whose
/// request was accepted.
abstract interface class PickupLocation {
  /// Asks for permission if needed. Throws [LocationException].
  Future<LatLng> current();
}

class DevicePickupLocation implements PickupLocation {
  /// Farther off than this, the point would send the buyer to the wrong place.
  static const _worstAccuracyMetres = 100;

  /// The key in `NSLocationTemporaryUsageDescriptionDictionary` on iOS.
  static const _purpose = 'Pickup';

  @override
  Future<LatLng> current() => guardLocation(() async {
    if (await Geolocator.getLocationAccuracy() ==
        LocationAccuracyStatus.reduced) {
      await _askForExact();
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    if (position.accuracy > _worstAccuracyMetres) {
      throw const LocationException(LocationProblem.imprecise);
    }
    return (lat: position.latitude, lng: position.longitude);
  });

  Future<void> _askForExact() async {
    // Android asks again for the exact position, iOS only for this one time.
    await Geolocator.requestPermission();
    var accuracy = await Geolocator.getLocationAccuracy();
    if (accuracy == LocationAccuracyStatus.reduced &&
        defaultTargetPlatform == TargetPlatform.iOS) {
      accuracy = await Geolocator.requestTemporaryFullAccuracy(
        purposeKey: _purpose,
      );
    }
    if (accuracy == LocationAccuracyStatus.reduced) {
      throw const LocationException(LocationProblem.imprecise);
    }
  }
}
