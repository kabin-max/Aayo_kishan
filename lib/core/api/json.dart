typedef Json = Map<String, Object?>;

double asDouble(Object? value) => (value! as num).toDouble();

double? asDoubleOrNull(Object? value) => (value as num?)?.toDouble();

DateTime asTime(Object? value) => DateTime.parse(value! as String);

/// A calendar day, without a time zone.
DateTime asDate(Object? value) =>
    DateTime.parse((value! as String).substring(0, 10));

String dateToJson(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

/// One page of a list endpoint.
class Page<T> {
  const Page(this.items, this.nextCursor);

  factory Page.fromJson(Json json, T Function(Json json) item) => Page([
    for (final entry in json['items']! as List) item(entry as Json),
  ], json['nextCursor'] as String?);

  final List<T> items;
  final String? nextCursor;
}
