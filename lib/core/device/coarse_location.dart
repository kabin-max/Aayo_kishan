import 'dart:async';

import 'package:geolocator/geolocator.dart';

enum LocationProblem { denied, blocked, off, unavailable }

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;
}

typedef LatLng = ({double lat, double lng});

/// Rounds to two decimals, about 1 km, so exact positions never leave the
/// phone.
LatLng roundLocation(double lat, double lng) => (
  lat: double.parse(lat.toStringAsFixed(2)),
  lng: double.parse(lng.toStringAsFixed(2)),
);

abstract interface class CoarseLocation {
  /// Asks for permission if needed. Throws [LocationException].
  Future<LatLng> current();
}

class DeviceCoarseLocation implements CoarseLocation {
  @override
  Future<LatLng> current() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationException(LocationProblem.off);
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        throw const LocationException(LocationProblem.denied);
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationException(LocationProblem.blocked);
      }
      final position = await _position();
      return roundLocation(position.latitude, position.longitude);
    } on LocationException {
      rethrow;
    } on Exception {
      throw const LocationException(LocationProblem.unavailable);
    }
  }

  Future<Position> _position() async {
    final last = await Geolocator.getLastKnownPosition();
    if (last != null &&
        DateTime.now().difference(last.timestamp) < const Duration(hours: 1)) {
      return last;
    }
    return Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 15),
      ),
    );
  }
}
