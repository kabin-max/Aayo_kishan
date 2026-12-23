import 'dart:async';

import 'package:aayo_kishan/features/orders/screens/requests_screen.dart';
import 'package:aayo_kishan/features/orders/widgets/request_card.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import '../listings/farmer_screen_host.dart';

const _list = 'GET /v1/orders';

Map<String, Object?> _order(
  String id,
  String status,
  String buyer, {
  bool withContact = false,
  String expiresAt = '2026-12-24T03:00:00.000Z',
}) => {
  ...orderJson(id, status: status, withContact: withContact),
  'expiresAt': expiresAt,
  'counterpart': {
    'id': 'c-$id',
    'name': buyer,
    'municipality': 'Lalitpur',
    'district': 'Lalitpur',
  },
};

final _all = [
  _order('o1', 'completed', 'Old Buyer'),
  _order('o2', 'accepted', 'Accepted Buyer', withContact: true),
  _order('o3', 'requested', 'New Buyer'),
  // The server has not marked this one yet.
  _order(
    'o4',
    'requested',
    'Late Buyer',
    expiresAt: '2026-12-23T03:59:00.000Z',
  ),
  _order(
    'o5',
    'requested',
    'Hurried Buyer',
    expiresAt: '2026-12-23T04:20:00.000Z',
  ),
];

void main() {
  setUpAll(loadFonts);

  testWidgets('new requests first, then accepted, then older', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    host.app.server.on(_list, (_) => ok(page(_all)));
    await host.open(const RequestsScreen(), size: const Size(360, 1600));

    final cards = tester
        .widgetList<RequestCard>(find.byType(RequestCard))
        .map((card) => card.order.id);
    expect(cards, ['o3', 'o5', 'o2', 'o1', 'o4']);
    expect(find.text('New request · 23 h left'), findsOneWidget);
    expect(find.text('New request · 20 min left'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(find.text('Tomato · 10 kg'), findsNWidgets(5));
    expect(find.text('Rs 800'), findsNWidgets(5));
    expect(find.text('Accept'), findsNWidgets(2));
    expect(find.text('Mark done'), findsOneWidget);
    await expectAccessible(tester);

    await host.tapText('Old Buyer');
    expect(find.text('at /orders/o1'), findsOneWidget);
    await host.close();
    handle.dispose();
  });

  testWidgets('accepting shows at once and then offers the call', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    final hold = Completer<Reply>();
    host.app.server
      ..on(_list, (_) => ok(page([orderJson('o1')])))
      ..on('POST /v1/orders/o1/accept', (_) => hold.future);
    await host.open(const RequestsScreen());
    await host.tapText('Accept');
    expect(find.text('Accepted'), findsOneWidget);
    // Too early to hand over: the server has not answered.
    await host.tapText('Mark done');
    expect(find.text(host.l10n.completeOrderConfirm), findsNothing);

    hold.complete(
      ok(orderJson('o1', status: 'accepted', version: 1, withContact: true)),
    );
    await host.settle();
    final launched = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/url_launcher'),
      (call) async {
        launched.add((call.arguments as Map)['url']);
        return true;
      },
    );
    await host.tapText('Call');
    expect(launched, ['tel:+9779811111111']);
    await host.close();
  });

  testWidgets('a refused answer is undone with a message', (tester) async {
    final host = FarmerHost(tester);
    host.app.server
      ..on(_list, (_) => ok(page([orderJson('o1')])))
      ..on('GET /v1/orders/o1', (_) => ok(orderJson('o1')))
      ..on(
        'POST /v1/orders/o1/accept',
        (_) => refuse(409, 'insufficient_stock'),
      );
    await host.open(const RequestsScreen());
    await host.tapText('Accept');
    expect(find.text(host.l10n.errorInsufficientStock), findsOneWidget);
    expect(find.text('New request · 23 h left'), findsOneWidget);
    expect(find.text('Accept'), findsOneWidget);
    await host.close();
  });

  testWidgets('declining asks first and moves the request down', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    host.app.server
      ..on(_list, (_) => ok(page([orderJson('o1')])))
      ..on(
        'POST /v1/orders/o1/decline',
        (_) => ok(orderJson('o1', status: 'declined', version: 1)),
      );
    await host.open(const RequestsScreen());
    await host.tapText('Decline');
    await host.tapText('Back');
    expect(host.app.server.count('POST /v1/orders/o1/decline'), 0);
    await host.tapText('Decline');
    await host.tapText('Decline');
    expect(find.text('Older'), findsOneWidget);
    expect(find.text('Declined'), findsOneWidget);
    await host.close();
  });

  testWidgets('marks done only after a yes', (tester) async {
    final host = FarmerHost(tester);
    host.app.server
      ..on(_list, (_) => ok(page([orderJson('o1', status: 'accepted')])))
      ..on(
        'POST /v1/orders/o1/complete',
        (_) => ok(orderJson('o1', status: 'completed', version: 1)),
      );
    await host.open(const RequestsScreen());
    await host.tapText('Mark done');
    await host.tapText('Back');
    expect(host.app.server.count('POST /v1/orders/o1/complete'), 0);
    await host.tapText('Mark done');
    await host.tapText('Mark done');
    expect(find.text('Completed'), findsOneWidget);
    await host.close();
  });

  testWidgets('without a number, Call opens the order', (tester) async {
    final host = FarmerHost(tester);
    host.app.server.on(
      _list,
      (_) => ok(page([orderJson('o1', status: 'accepted')])),
    );
    await host.open(const RequestsScreen());
    await host.tapText('Call');
    expect(find.text('at /orders/o1'), findsOneWidget);
    await host.close();
  });

  testWidgets('loading, error, then empty', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    final hold = Completer<Reply>();
    host.app.server.on(_list, (_) => hold.future);
    await host.open(const RequestsScreen(), settled: false);
    await tester.pump();
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    hold.complete(refuse(500, 'internal'));
    await host.settle();
    expect(find.text(host.l10n.errorInternal), findsOneWidget);
    await expectAccessible(tester);

    host.app.server.on(_list, (_) => ok(page([])));
    await host.tapText('Try again');
    expect(find.text('No requests yet'), findsOneWidget);
    await expectAccessible(tester);
    await host.close();
    handle.dispose();
  });

  testWidgets('time left and new requests stay up to date', (tester) async {
    final host = FarmerHost(tester);
    host.app.server.on(_list, (_) => ok(page([orderJson('o1')])));
    await host.open(const RequestsScreen());
    host.app.now = host.app.now.add(const Duration(hours: 5));
    await tester.pump(const Duration(minutes: 1));
    expect(find.text('New request · 18 h left'), findsOneWidget);

    host.app.server.on(
      _list,
      (_) => ok(page([orderJson('o2'), orderJson('o1')])),
    );
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await host.settle();
    expect(find.byType(RequestCard), findsNWidgets(2));
    await host.close();
  });

  testSmallPhones('Requests', (host, size, scale) async {
    host.app.server.on(_list, (_) => ok(page(_all)));
    await host.open(const RequestsScreen(), size: size, textScale: scale);
    expect(find.byType(RequestCard), findsNWidgets(5));
    await host.tapText(host.l10n.completeOrder);
    expect(find.text(host.l10n.completeOrderConfirm), findsOneWidget);
  });
}
