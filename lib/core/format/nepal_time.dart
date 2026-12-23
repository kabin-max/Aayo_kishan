/// Today's date in Nepal, whatever time zone the phone is set to. Nepal is
/// 5 hours 45 minutes ahead of UTC all year.
DateTime nepalToday(DateTime now) {
  final nepal = now.toUtc().add(const Duration(hours: 5, minutes: 45));
  return DateTime(nepal.year, nepal.month, nepal.day);
}
