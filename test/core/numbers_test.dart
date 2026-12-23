import 'package:aayo_kishan/core/format/numbers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('groups digits the South Asian way', () {
    expect(formatNumber(0, nepali: false), '0');
    expect(formatNumber(800, nepali: false), '800');
    expect(formatNumber(2000, nepali: false), '2,000');
    expect(formatNumber(100000, nepali: false), '1,00,000');
    expect(formatNumber(12345678, nepali: false), '1,23,45,678');
  });

  test('keeps only useful decimals', () {
    expect(formatNumber(12.5, nepali: false), '12.5');
    expect(formatNumber(12.05, nepali: false), '12.05');
    expect(formatNumber(12.00, nepali: false), '12');
    expect(formatNumber(-0.001, nepali: false), '0');
    expect(formatNumber(-1500, nepali: false), '-1,500');
  });

  test('uses Devanagari digits in Nepali', () {
    expect(formatRupees(2000, nepali: true), 'रु २,०००');
    expect(formatRupees(2000, nepali: false), 'Rs 2,000');
  });
}
