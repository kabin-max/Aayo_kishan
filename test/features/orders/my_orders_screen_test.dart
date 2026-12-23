import 'dart:async';

import 'package:aayo_kishan/core/router/routes.dart';
import 'package:aayo_kishan/features/orders/widgets/my_order_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/buyer_app.dart';
import '../../support/fakes.dart';
import '../../support/json.dart';

const list = 'GET /v1/orders';
const _launcher = MethodChannel('plugins.flutter.io/url_launcher');

void main() {
  setUpAll(loadKisanFonts);

  Future<BuyerApp> open(
    WidgetTester tester,
    List<Map<String, Object?>> orders,
  ) async {
    final buyer = BuyerApp(tester);
    buyer.server.on(list, (_) => ok(page(orders)));
    await buyer.open(Routes.orders, size: const Size(360, 1400));
    return buyer;
  }

  Finder card(String id) =>
      find.byWidgetPredicate((w) => w is MyOrderCard && w.order.id == id);
  Finder inCard(String id, String text) =>
      find.descendant(of: card(id), matching: find.textContaining(text));

  testWidgets('sorts by what needs doing, each with its action', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final buyer = await open(tester, [
      orderJson('declined', status: 'declined'),
      orderJson('done', status: 'completed'),
      {...orderJson('late'), 'expiresAt': '2026-12-23T03:30:00.000Z'},
      orderJson('waiting'),
      orderJson('accepted', status: 'accepted', withContact: true),
    ]);
    final order = tester
        .widgetList<MyOrderCard>(find.byType(MyOrderCard))
        .map((w) => w.order.id);
    expect(order, ['accepted', 'waiting', 'done', 'declined', 'late']);
    expect(find.text('५ अर्डर'), findsOneWidget);
    expect(inCard('accepted', nepali.call), findsOneWidget);
    expect(inCard('accepted', nepali.orderDetails), findsOneWidget);
    expect(inCard('waiting', '२३\u00a0घण्टा\u00a0बाँकी'), findsOneWidget);
    expect(inCard('waiting', nepali.cancelOrder), findsOneWidget);
    expect(inCard('done', nepali.rateFarmer), findsOneWidget);
    expect(inCard('late', nepali.statusExpired), findsOneWidget);
    expect(inCard('late', nepali.cancelOrder), findsNothing);
    await buyer.meetsGuidelines();
    handle.dispose();
  });

  testWidgets('cards, Details and Rate open the order', (tester) async {
    final buyer = await open(tester, [
      orderJson('o1', status: 'accepted', withContact: true),
      orderJson('o2', status: 'completed'),
      {...orderJson('o3', status: 'completed'), 'reviewed': true},
    ]);
    expect(find.text(nepali.rateFarmer), findsOneWidget);
    for (final (target, id) in [
      (find.text(nepali.orderDetails), 'o1'),
      (find.text(nepali.rateFarmer), 'o2'),
      (card('o3'), 'o3'),
    ]) {
      await buyer.tap(target);
      expect(find.text('order $id'), findsOneWidget);
      buyer.router.pop();
      await buyer.settle();
    }
  });

  testWidgets('Call opens the phone, shows the number, or the order', (
    tester,
  ) async {
    final launched = <Object?>[];
    var works = true;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_launcher, (call) async {
      launched.add((call.arguments as Map)['url']);
      return works;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(_launcher, null));
    final buyer = await open(tester, [
      orderJson('o1', status: 'accepted', withContact: true),
      orderJson('o2', status: 'accepted'),
    ]);
    await buyer.tap(find.text(nepali.call).first);
    expect(launched.single, 'tel:+9779811111111');
    works = false;
    await buyer.tap(find.text(nepali.call).first);
    expect(find.text(nepali.callFailed('+9779811111111')), findsOneWidget);
    await buyer.tap(find.text(nepali.call).last);
    expect(find.text('order o2'), findsOneWidget);
  });

  testWidgets('cancelling shows at once and is undone when refused', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final buyer = await open(tester, [orderJson('o1')]);
    final hold = Completer<Reply>();
    buyer.server
      ..on('POST /v1/orders/o1/cancel', (_) => hold.future)
      ..on('GET /v1/orders/o1', (_) => ok(orderJson('o1')));

    await buyer.tapText(nepali.cancelOrder);
    await buyer.meetsGuidelines();
    await buyer.tapText(nepali.actionBack);
    expect(buyer.server.count('POST /v1/orders/o1/cancel'), 0);

    await buyer.tapText(nepali.cancelOrder);
    await buyer.tap(find.text(nepali.cancelOrder).last);
    expect(inCard('o1', nepali.statusCancelled), findsOneWidget);
    hold.complete(refuse(500, 'internal'));
    await buyer.settle();
    expect(inCard('o1', nepali.statusRequested), findsOneWidget);
    expect(find.text(nepali.errorInternal), findsOneWidget);

    buyer.server.on(
      'POST /v1/orders/o1/cancel',
      (_) => ok(orderJson('o1', status: 'cancelled', version: 1)),
    );
    await buyer.tapText(nepali.cancelOrder);
    await buyer.tap(find.text(nepali.cancelOrder).last);
    expect(inCard('o1', nepali.statusCancelled), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a request expires while the screen is open', (tester) async {
    final buyer = await open(tester, [orderJson('o1')]);
    buyer.app.now = DateTime.utc(2026, 12, 24, 3);
    await tester.pump(const Duration(minutes: 1));
    expect(inCard('o1', nepali.statusExpired), findsOneWidget);
  });

  testWidgets('loading, error and empty', (tester) async {
    final handle = tester.ensureSemantics();
    final buyer = BuyerApp(tester);
    final hold = Completer<Reply>();
    buyer.server
      ..on(list, (_) => hold.future)
      ..on('GET /v1/listings', (_) => ok(page([])));
    await buyer.open(Routes.orders);
    expect(find.byType(MyOrderSkeletons), findsOneWidget);
    hold.complete(refuse(500, 'internal'));
    await buyer.settle();
    expect(find.text(nepali.errorInternal), findsOneWidget);
    await buyer.meetsGuidelines();

    buyer.server.on(list, (_) => ok(page([])));
    await buyer.tapText(nepali.actionRetry);
    expect(find.text(nepali.myOrdersEmpty), findsOneWidget);
    await buyer.meetsGuidelines();
    await buyer.tapText(nepali.goToBrowse);
    expect(find.text(nepali.browseEmpty), findsOneWidget);
    handle.dispose();
  });

  testWidgets('a failed refresh keeps the orders and says why', (tester) async {
    final buyer = await open(tester, [orderJson('o1')]);
    buyer.server.isOffline = true;
    await tester.fling(card('o1'), const Offset(0, 500), 1500);
    await buyer.settle();
    await buyer.settle();
    expect(card('o1'), findsOneWidget);
    expect(find.text(nepali.errorOffline), findsOneWidget);
  });

  testSmallPhone('orders and the cancel question fit', (phone) async {
    final buyer = phone.buyer;
    final long = {
      'nameNe': 'चम्सुरको ताजा सागपात',
      'nameEn': 'Broad leaf mustard greens',
      'quantityKg': 99999.5,
      'total': 9999950000,
    };
    buyer.server.on(
      list,
      (_) => ok(
        page([
          {...orderJson('o1'), ...long},
          {...orderJson('o2', status: 'accepted', withContact: true), ...long},
          {...orderJson('o3', status: 'completed'), ...long},
          {...orderJson('o4', status: 'declined'), ...long},
        ]),
      ),
    );
    await phone.open(Routes.orders);
    final cancel = find.text(phone.l10n.cancelOrder);
    await buyer.tester.scrollUntilVisible(cancel, 100);
    await buyer.tester.ensureVisible(cancel);
    await buyer.settle();
    await buyer.tap(cancel);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(buyer.tester.takeException(), isNull);
    buyer.router.pop();
    await buyer.settle();
    await buyer.scrollThrough();
  });
}
