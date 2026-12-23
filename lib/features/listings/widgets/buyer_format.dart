import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/bikram_sambat.dart';
import '../../../core/format/nepal_time.dart';
import '../../../core/format/numbers.dart';
import '../../../l10n/l10n.dart';

/// Whether the phone's text is so large that rows should become columns.
bool hasLargeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 13;

/// Keeps a short text such as "6 km away" on one line.
String unbroken(String text) => text.replaceAll(' ', '\u00a0');

/// Numbers, places and dates as the buyer screens write them.
extension BuyerTexts on AppLocalizations {
  String number(num value) => formatNumber(value, nepali: isNepali);
  String rupees(num value) => formatRupees(value, nepali: isNepali);

  /// The text on the price badge, "रु ८० / के.जी.".
  String priceTag(num price) => '${rupees(price)} / $unitKg';

  /// One decimal, such as 4.5.
  String rating(double value) => number((value * 10).round() / 10);

  /// The last day a listing is on sale. [day] is a date in Nepal.
  String untilDay(DateTime day, DateTime now) => availableUntilDate(
    day == nepalToday(now)
        ? dateToday
        : formatNepalDay(day, nepali: isNepali, localeName: localeName),
  );

  /// When a list was saved: only the time if that was today.
  String savedTime(DateTime at, DateTime now) {
    final local = now.toLocal();
    if (DateUtils.isSameDay(at, local)) {
      return DateFormat.jm(localeName).format(at);
    }
    if (isNepali) {
      final bs = toBikramSambat(at);
      if (bs != null) {
        return '${bs.formatNepali()}, ${DateFormat.jm(localeName).format(at)}';
      }
    }
    return DateFormat.MMMd(localeName).add_jm().format(at);
  }
}
