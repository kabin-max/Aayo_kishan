import 'package:aayo_kishan/features/orders/screens/order_detail_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import '../../support/order_auth_screens.dart';

const load = 'GET /v1/orders/o1';
const listing = 'GET /v1/listings/l1';

void main() {
  setUpAll(loadKisanFonts);
  late TestApp app;

  Future<void> open(
    WidgetTester tester,
    Map<String, Object?> order, {
    String role = 'consumer',
    String language = 'ne',
  }) async {
    app = TestApp();
    await tester.runAsync(() => app.startSignedIn(role: role));
    app.server
      ..on(load, (_) => ok(order))
      ..on(listing, (_) => ok(listingJson('l1')))
      ..on('GET /v1/listings/mine', (_) => ok(page([])));
    await showScreen(
      tester,
      app,
      const OrderDetailScreen(id: 'o1'),
      language: language,
    );
  }

  for (final language in ['ne', 'en']) {
    for (final (role, order) in [
      ('farmer', orderJson('o1')),
      ('farmer', orderJson('o1', status: 'accepted', withContact: true)),
      ('consumer', orderJson('o1')),
      (
        'consumer',
        {
          ...orderJson('o1', status: 'accepted'),
          'contact': {'phone': '+9779811111111', 'lat': 27.5, 'lng': 85.5},
        },
      ),
      ('consumer', orderJson('o1', status: 'declined')),
      ('consumer', orderJson('o1', status: 'completed')),
    ]) {
      testWidgets(
        'is accessible and fits ($language, $role, ${order['status']})',
        (tester) async {
          setPhone(tester);
          await open(tester, order, role: role, language: language);
          await expectAccessible(tester);
          for (final scale in [1.0, 2.0]) {
            setPhone(tester, width: 320, textScale: scale);
            await tester.pump();
            expect(tester.takeException(), isNull);
            await tapText(tester, app.languageTexts.report);
            await expectAccessible(tester);
            expect(tester.takeException(), isNull);
            await tester.tap(find.byIcon(Icons.close_rounded).last);
            await answer(tester);
          }
        },
      );
    }
  }
}
