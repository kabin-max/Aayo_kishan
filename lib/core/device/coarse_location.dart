import 'dart:async';

import 'package:geolocator/geolocator.dart';

enum LocationProblem { denied, blocked, off, imprecise, unavailable }

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;
}

typedef LatLng = ({double lat, double lng});

/// Rounds to two decimals, about 1 km. A buyer's exact position never leaves
/// the phone.
LatLng roundLocation(double lat, double lng) => (
  lat: double.parse(lat.toStringAsFixed(2)),
  lng: double.parse(lng.toStringAsFixed(2)),
);

abstract interface class CoarseLocation {
  /// Asks for permission if needed. Throws [LocationException].
  Future<LatLng> current();
}

/// Checks that location is on and allowed, then runs [read]. Every failure
/// becomes a [LocationException].
Future<LatLng> guardLocation(Future<LatLng> Function() read) async {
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
    return await read();
  } on LocationException {
    rethrow;
  } on Exception {
    throw const LocationException(LocationProblem.unavailable);
  }
}

class DeviceCoarseLocation implements CoarseLocation {
  @override
  Future<LatLng> current() => guardLocation(() async {
    final position = await _position();
    return roundLocation(position.latitude, position.longitude);
  });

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
