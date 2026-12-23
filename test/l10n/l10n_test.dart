import 'dart:convert';
import 'dart:io';

import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/features/orders/data/order.dart';
import 'package:aayo_kishan/l10n/l10n.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Map<String, Object?> arb(String language) =>
      jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync())
          as Map<String, Object?>;

  test('both languages have the same texts, none empty', () {
    Map<String, Object?> texts(String language) =>
        arb(language)..removeWhere((key, _) => key.startsWith('@'));
    final ne = texts('ne');
    final en = texts('en');
    expect(ne.keys, en.keys);
    expect([...ne.values, ...en.values], everyElement(isNotEmpty));
  });

  test('every error and status has its own text in both languages', () {
    for (final l in [
      lookupAppLocalizations(const Locale('ne')),
      lookupAppLocalizations(const Locale('en')),
    ]) {
      final statuses = OrderStatus.values.map(l.orderStatus).toSet();
      expect(statuses, hasLength(OrderStatus.values.length));
      expect(ErrorCode.values.map(l.error), everyElement(isNotEmpty));
    }
    expect(
      lookupAppLocalizations(const Locale('ne'))
          .orderStatus(OrderStatus.accepted),
      'स्वीकृत',
    );
  });

  test('Nepali is first', () {
    expect(AppLocalizations.supportedLocales.first.languageCode, 'ne');
  });

  testWidgets('material_ui widgets get Nepali texts', (tester) async {
    late String cancel;
    late String post;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ne'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: kisanLocalizationsDelegates,
        home: Builder(
          builder: (context) {
            cancel = MaterialLocalizations.of(context).cancelButtonLabel;
            post = context.l10n.postListing;
            return const SizedBox();
          },
        ),
      ),
    );
    expect(cancel, matches(RegExp('[ऀ-ॿ]')));
    expect(post, 'पोस्ट गर्नुहोस्');
  });
}
