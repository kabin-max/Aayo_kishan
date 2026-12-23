import 'dart:io';

import 'package:aayo_kishan/features/listings/widgets/produce_icon.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every vegetable in the seed data has its own drawing', () {
    final seed = File('backend/db/seed.sql').readAsStringSync();
    final ids = [
      for (final row in RegExp(r"\((\d+),\s*'").allMatches(seed))
        int.parse(row[1]!),
    ];
    final names = ids.map(produceIconName).toSet();
    expect(ids, hasLength(24));
    expect(names, hasLength(24));
    expect(names, isNot(contains('vegetable')));
    for (final name in {...names, produceIconName(999)}) {
      expect(File('assets/icons/$name.svg').existsSync(), isTrue, reason: name);
    }
  });
}
