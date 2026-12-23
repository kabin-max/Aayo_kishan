import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

Uri callUri(String phone) =>
    Uri(scheme: 'tel', path: phone.replaceAll(RegExp('[^0-9+]'), ''));

/// Opens the phone's dialler. False means the screen should show the number.
Future<bool> openDialler(
  String phone, {
  Future<bool> Function(Uri uri) launch = launchUrl,
}) async {
  try {
    return await launch(callUri(phone));
  } on PlatformException {
    return false;
  }
}
