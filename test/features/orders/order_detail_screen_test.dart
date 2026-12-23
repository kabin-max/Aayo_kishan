import 'dart:async';

import 'package:aayo_kishan/features/orders/screens/order_detail_screen.dart';
import 'package:aayo_kishan/features/orders/widgets/order_detail_loading.dart';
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

  testWidgets('a farmer accepts and then gets the phone number', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester, orderJson('o1'), role: 'farmer');
    expect(find.text('Nabin Rai'), findsOneWidget);
    expect(find.text('रु ८००'), findsOneWidget);
    expect(find.text(ne.call), findsNothing);

    final reply = Completer<Reply>();
    app.server.on('POST /v1/orders/o1/accept', (_) => reply.future);
    await tapText(tester, ne.acceptOrder);
    // Shown at once, but nothing more can be tapped until the server answers.
    expect(find.text(ne.statusAccepted), findsNWidgets(2));
    expect(find.text(ne.completeOrder), findsNothing);

    reply.complete(
      ok(orderJson('o1', status: 'accepted', version: 1, withContact: true)),
    );
    await answer(tester);
    expect(find.text('+977 9811111111'), findsOneWidget);
    expect(find.text(ne.showOnMap), findsNothing);
    expect(find.text(ne.cashOnHandover), findsNothing);
  });

  testWidgets('a refused answer is undone and explained', (tester) async {
    setPhone(tester);
    await open(tester, orderJson('o1'), role: 'farmer');
    app.server
      ..on('POST /v1/orders/o1/decline', (_) => refuse(409, 'invalid_status'))
      ..on(load, (_) => ok(orderJson('o1', status: 'cancelled', version: 1)));
    await tapText(tester, ne.declineOrder);
    expect(find.text(ne.declineOrderConfirm), findsOneWidget);
    await tapText(tester, ne.declineOrder);
    expect(find.text(ne.errorInvalidStatus), findsOneWidget);
    expect(find.text(ne.statusCancelled), findsNWidgets(2));
    expect(find.text(ne.acceptOrder), findsNothing);
  });

  testWidgets('a farmer confirms before marking done', (tester) async {
    setPhone(tester);
    await open(
      tester,
      orderJson('o1', status: 'accepted', withContact: true),
      role: 'farmer',
    );
    app.server.on(
      'POST /v1/orders/o1/complete',
      (_) => ok(orderJson('o1', status: 'completed', version: 1)),
    );
    await tapText(tester, ne.completeOrder);
    expect(find.text(ne.completeOrderConfirm), findsOneWidget);
    await tapText(tester, ne.actionBack);
    expect(app.server.count('POST /v1/orders/o1/complete'), 0);

    await tapText(tester, ne.completeOrder);
    await tapText(tester, ne.completeOrder);
    expect(find.text(ne.statusCompleted), findsNWidgets(2));
    expect(find.text(ne.call), findsNothing);
    expect(find.text(ne.sendReview), findsNothing);
  });

  testWidgets('a buyer cancels while waiting', (tester) async {
    setPhone(tester);
    await open(tester, orderJson('o1'));
    app.server.on(
      'POST /v1/orders/o1/cancel',
      (_) => ok(orderJson('o1', status: 'cancelled', version: 1)),
    );
    await tapText(tester, ne.cancelOrder);
    await tapText(tester, ne.cancelOrder);
    expect(find.text(ne.statusCancelled), findsNWidgets(2));
    await tapText(tester, ne.goToBrowse);
    expect(find.text('/consumer/browse'), findsOneWidget);
  });

  testWidgets('an accepted buyer can call and open the exact point', (
    tester,
  ) async {
    setPhone(tester);
    final opened = fakeLauncher(works: true);
    await open(tester, {
      ...orderJson('o1', status: 'accepted'),
      'contact': {'phone': '+9779811111111', 'lat': 27.58412, 'lng': 85.52131},
    });
    // The place of the listing, not the farmer's own address.
    expect(find.textContaining('Panauti, Kavre'), findsOneWidget);
    await tapText(tester, ne.call);
    await tapText(tester, ne.showOnMap);
    expect(opened.first, 'tel:+9779811111111');
    expect(Uri.decodeFull(opened.last), contains('27.58412,85.52131'));
  });

  testWidgets('says what to do when the phone or map does not open', (
    tester,
  ) async {
    setPhone(tester);
    fakeLauncher(works: false);
    await open(tester, {
      ...orderJson('o1', status: 'accepted'),
      'contact': {'phone': '+9779811111111', 'lat': 27.5, 'lng': 85.5},
    });
    await tapText(tester, ne.showOnMap);
    expect(find.text(ne.mapFailed), findsOneWidget);
    await tapText(tester, ne.call);
    expect(find.text(ne.callFailed('+977 9811111111')), findsOneWidget);
  });

  testWidgets('without coordinates only the place is shown', (tester) async {
    setPhone(tester);
    await open(tester, orderJson('o1', status: 'accepted', withContact: true));
    expect(find.textContaining('Panauti, Kavre'), findsOneWidget);
    expect(find.text(ne.call), findsOneWidget);
    expect(find.text(ne.showOnMap), findsNothing);
  });

  testWidgets('a farmer never sees a map, even with coordinates', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester, {
      ...orderJson('o1', status: 'accepted'),
      'contact': {'phone': '+9779811111111', 'lat': 27.5, 'lng': 85.5},
    }, role: 'farmer');
    expect(find.text(ne.call), findsOneWidget);
    expect(find.text(ne.showOnMap), findsNothing);
  });

  testWidgets('a cancelled request does not say who cancelled it', (
    tester,
  ) async {
    setPhone(tester);
    // The Kisan team removed the listing, which cancels waiting requests.
    await open(tester, orderJson('o1', status: 'cancelled'), language: 'en');
    expect(find.text('Cancelled'), findsNWidgets(2));
    expect(
      find.textContaining(RegExp('you cancel|by you|buyer')),
      findsNothing,
    );
    expect(find.text(en.cancelOrder), findsNothing);
  });

  testWidgets('an overdue request shows as expired', (tester) async {
    setPhone(tester);
    await open(tester, {
      ...orderJson('o1'),
      'expiresAt': '2026-12-23T03:59:00.000Z',
    });
    expect(find.text(ne.statusExpired), findsNWidgets(2));
    expect(find.text(ne.cancelOrder), findsNothing);
  });

  testWidgets('a buyer rates once after completion', (tester) async {
    setPhone(tester);
    await open(tester, orderJson('o1', status: 'completed'));
    app.server.on('POST /v1/orders/o1/review', (_) => ok({'id': 'r1'}, 201));
    await tester.tap(find.byIcon(Icons.star_outline_rounded).at(3));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'राम्रो');
    await tapText(tester, ne.sendReview);
    expect(app.server.calls.last.body, {'rating': 4, 'comment': 'राम्रो'});
    expect(find.text(ne.reviewSent), findsOneWidget);
    expect(find.text(ne.sendReview), findsNothing);
  });

  testWidgets('reports the other person', (tester) async {
    setPhone(tester);
    await open(tester, orderJson('o1'));
    app.server.on('POST /v1/reports', (_) => refuse(429, 'rate_limited'));
    await tapText(tester, ne.report);
    await tapText(tester, ne.reportNoShow);
    await tester.enterText(find.byType(TextField), 'x');
    await tapText(tester, ne.reportSend);
    expect(find.text(ne.errorRateLimited), findsOneWidget);

    app.server.on('POST /v1/reports', (_) => ok({'id': 'r1'}, 201));
    await tapText(tester, ne.reportSend);
    expect(app.server.calls.last.body, {
      'targetType': 'user',
      'targetId': 'c1',
      'reason': 'noShow: x',
    });
    expect(find.text(ne.reportSent), findsOneWidget);
  });

  testWidgets('loading, then an error with a way to try again', (tester) async {
    setPhone(tester);
    app = TestApp();
    await tester.runAsync(() => app.startSignedIn(role: 'consumer'));
    final reply = Completer<Reply>();
    app.server
      ..on(load, (_) => reply.future)
      ..on(listing, (_) => ok(listingJson('l1')));
    await showScreen(tester, app, const OrderDetailScreen(id: 'o1'));
    expect(find.byType(OrderDetailLoading), findsOneWidget);
    reply.complete(refuse(500, 'internal'));
    await answer(tester);
    expect(find.text(ne.errorInternal), findsOneWidget);

    app.server.on(load, (_) => ok(orderJson('o1')));
    await tapText(tester, ne.actionRetry);
    expect(find.text('Nabin Rai'), findsOneWidget);
  });

  testWidgets('a missing order leads back to the list', (tester) async {
    setPhone(tester);
    app = TestApp();
    await tester.runAsync(() => app.startSignedIn());
    app.server.on(load, (_) => refuse(404, 'not_found'));
    await showScreen(tester, app, const OrderDetailScreen(id: 'o1'));
    await tapText(tester, ne.actionBack);
    expect(find.text('/farmer/requests'), findsOneWidget);
  });
}
