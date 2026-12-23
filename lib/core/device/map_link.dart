import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// A pin on the map. Phones with a map app open it there, others in the
/// browser.
Uri mapUri(double lat, double lng) => Uri.https(
  'www.google.com',
  '/maps/search/',
  {'api': '1', 'query': '$lat,$lng'},
);

/// Shows the pickup point. False means nothing could open it.
Future<bool> openMap(
  double lat,
  double lng, {
  Future<bool> Function(Uri uri)? launch,
}) async {
  final open =
      launch ??
      (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
  try {
    return await open(mapUri(lat, lng));
  } on PlatformException {
    return false;
  }
}
