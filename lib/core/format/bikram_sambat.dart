import 'package:intl/intl.dart';

import 'numbers.dart';

/// A date in the Bikram Sambat calendar.
class BikramSambatDate {
  const BikramSambatDate(this.year, this.month, this.day);

  final int year;
  final int month; // 1 = Baisakh .. 12 = Chaitra
  final int day;

  String formatNepali() {
    final dayText = toDevanagariDigits('$day');
    return '$dayText ${_nepaliMonths[month - 1]}';
  }
}

const _nepaliMonths = [
  'वैशाख',
  'जेठ',
  'असार',
  'श्रावण',
  'भदौ',
  'आश्विन',
  'कार्तिक',
  'मंसिर',
  'पुष',
  'माघ',
  'फागुन',
  'चैत',
];

// Month lengths from Baisakh (1) to Chaitra (12) for BS 2080-2085
// (covering 2023-04-14 to 2029-04-13 AD).
const _bsMonthDays = <int, List<int>>{
  2080: [31, 32, 31, 32, 31, 30, 30, 30, 29, 29, 30, 30],
  2081: [31, 32, 31, 32, 31, 30, 30, 30, 29, 30, 29, 31],
  2082: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
  2083: [31, 31, 32, 31, 31, 31, 30, 29, 30, 29, 30, 30],
  2084: [31, 31, 32, 31, 31, 30, 30, 30, 29, 30, 30, 30],
  2085: [31, 32, 31, 32, 30, 31, 30, 30, 29, 30, 30, 30],
};

// 2080-01-01 BS == 2023-04-14 AD.
final _anchorAd = DateTime.utc(2023, 4, 14);
const _anchorBsYear = 2080;

/// Converts a calendar [day] in AD to Bikram Sambat, or returns `null` when
/// outside the supported 2080-2085 BS range.
BikramSambatDate? toBikramSambat(DateTime day) {
  final target = DateTime.utc(day.year, day.month, day.day);
  var remaining = target.difference(_anchorAd).inDays;
  if (remaining < 0) return null;

  for (var year = _anchorBsYear; year <= 2085; year++) {
    final months = _bsMonthDays[year]!;
    for (var m = 0; m < 12; m++) {
      final daysInMonth = months[m];
      if (remaining < daysInMonth) {
        return BikramSambatDate(year, m + 1, remaining + 1);
      }
      remaining -= daysInMonth;
    }
  }
  return null;
}

/// Formats a calendar day: Bikram Sambat in Nepali (e.g. "८ पुष"),
/// Gregorian in English (e.g. "December 23").
String formatNepalDay(
  DateTime day, {
  required bool nepali,
  required String localeName,
}) {
  if (nepali) {
    final bs = toBikramSambat(day);
    if (bs != null) return bs.formatNepali();
  }
  return DateFormat.MMMMd(localeName).format(day);
}

/// Formats a Nepal-local date and time, using Bikram Sambat when [nepali] is
/// true (e.g. "बुध, ८ पुष, ८:४५ बिहान").
String formatNepalDateTime(
  DateTime nepalTime, {
  required bool nepali,
  required String localeName,
}) {
  if (nepali) {
    final bs = toBikramSambat(nepalTime);
    if (bs != null) {
      final weekday = DateFormat.E(localeName).format(nepalTime);
      final time = DateFormat.jm(localeName).format(nepalTime);
      return '$weekday, ${bs.formatNepali()}, $time';
    }
  }
  return DateFormat.MMMEd(localeName).add_jm().format(nepalTime);
}
