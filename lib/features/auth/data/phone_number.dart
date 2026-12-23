/// Turns Devanagari digits into 0-9.
String toAsciiDigits(String text) => text.replaceAllMapped(
  RegExp('[०-९]'),
  (m) => '${m[0]!.codeUnitAt(0) - 0x966}',
);

/// Accepts spaces, dashes, Devanagari digits and a leading 977, and returns
/// `+977` with ten digits, or null when it is not a Nepali mobile number.
String? normalizePhone(String input) {
  final digits = toAsciiDigits(input).replaceAll(RegExp(r'[\s\-()]'), '');
  final match = RegExp(r'^(?:\+?977)?(9\d{9})$').firstMatch(digits);
  return match == null ? null : '+977${match[1]}';
}
