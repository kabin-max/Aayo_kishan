import 'package:aayo_kishan/core/format/bikram_sambat.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });
  group('toBikramSambat', () {
    test('converts anchor and leap-year boundary dates accurately', () {
      expect(toBikramSambat(DateTime(2023, 4, 14))?.year, 2080);
      expect(toBikramSambat(DateTime(2023, 4, 14))?.month, 1);
      expect(toBikramSambat(DateTime(2023, 4, 14))?.day, 1);

      expect(toBikramSambat(DateTime(2024, 4, 13))?.year, 2081);
      expect(toBikramSambat(DateTime(2024, 4, 13))?.month, 1);
      expect(toBikramSambat(DateTime(2024, 4, 13))?.day, 1);

      // 2026-12-23 is 8 Poush 2083 BS.
      final dec23 = toBikramSambat(DateTime(2026, 12, 23))!;
      expect(dec23.year, 2083);
      expect(dec23.month, 9);
      expect(dec23.day, 8);
      expect(dec23.formatNepali(), '८ पुष');
    });

    test('returns null outside supported range', () {
      expect(toBikramSambat(DateTime(2020, 1, 1)), isNull);
      expect(toBikramSambat(DateTime(2035, 1, 1)), isNull);
    });
  });

  test('formatNepalDay uses Bikram Sambat in Nepali and Gregorian in English', () {
    final day = DateTime(2026, 12, 23);
    expect(
      formatNepalDay(day, nepali: true, localeName: 'ne'),
      '८ पुष',
    );
    expect(
      formatNepalDay(day, nepali: false, localeName: 'en'),
      'December 23',
    );
  });
}
