const _devanagariDigits = '०१२३४५६७८९';

/// Formats [value] with South Asian grouping (1,00,000) and at most two
/// decimals, using Devanagari digits when [nepali] is true.
String formatNumber(num value, {required bool nepali}) {
  final fixed = value.abs().toStringAsFixed(2);
  final whole = fixed.substring(0, fixed.length - 3);
  final decimals = fixed
      .substring(fixed.length - 2)
      .replaceFirst(RegExp(r'0+$'), '');

  var grouped = whole;
  if (whole.length > 3) {
    final head = whole.substring(0, whole.length - 3);
    final tail = whole.substring(whole.length - 3);
    final pairs = head.replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',');
    grouped = '$pairs,$tail';
  }

  final isNegative = value < 0 && double.parse(fixed) != 0;
  final text =
      '${isNegative ? '-' : ''}$grouped${decimals.isEmpty ? '' : '.$decimals'}';
  return nepali ? toDevanagariDigits(text) : text;
}

String formatRupees(num value, {required bool nepali}) =>
    '${nepali ? 'रु' : 'Rs'} ${formatNumber(value, nepali: nepali)}';

String toDevanagariDigits(String text) => text.replaceAllMapped(
  RegExp('[0-9]'),
  (m) => _devanagariDigits[int.parse(m[0]!)],
);
