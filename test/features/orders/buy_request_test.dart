import 'dart:async';

import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:aayo_kishan/features/listings/data/listing.dart';
import 'package:aayo_kishan/features/orders/data/order.dart';
import 'package:aayo_kishan/features/orders/state/order_actions.dart';
import 'package:aayo_kishan/features/orders/state/orders_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

const route = 'POST /v1/orders';

void main() {
  late TestApp app;

  Future<void> start({TestApp? over, String user = 'u1'}) async {
    app = over ?? TestApp();
    app.server
      ..on('GET /v1/orders', (_) => ok(page([])))
      ..on(route, (call) => ok(orderJson(call.body['id']! as String), 201));
    await app.startSignedIn(role: 'consumer', id: user);
  }

  /// The same phone after the app was closed and opened.
  Future<void> restart() => start(
    over: TestApp(secure: app.secure, local: app.local),
  );

  Listing listing([Map<String, Object?> change = const {}]) =>
      Listing.fromJson({...listingJson('l1'), ...change});

  Future<Order> buy([double quantity = 10, Listing? of]) => app.container
      .read(orderActionsProvider.notifier)
      .request(of ?? listing(), quantity);

  List<Object?> sentIds() => [
    for (final call in app.server.calls)
      if (call.route == route) call.body['id'],
  ];

  Matcher throwsCode(ErrorCode code) =>
      throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  Future<void> loseAnswer() async {
    app.server.on(route, (call) => throw noInternet(call.options));
    await expectLater(buy(), throwsCode(ErrorCode.offline));
  }

  void answer() => app.server.on(
    route,
    (call) => ok(orderJson(call.body['id']! as String), 201),
  );

  test('sends an id but no price, and goes on top of the list', () async {
    await start();
    app.server.on('GET /v1/orders', (_) => ok(page([orderJson('o1')])));
    app.container.listen(ordersProvider, (_, _) {});
    await app.container.read(serverOrdersProvider.future);
    final order = await buy();
    final sent = app.server.calls.singleWhere((c) => c.route == route);
    expect(sent.body, {'id': order.id, 'listingId': 'l1', 'quantityKg': 10.0});
    final items = app.container.read(ordersProvider).requireValue.items;
    expect(items.map((o) => o.id), [order.id, 'o1']);
  });

  test('a lost answer is retried with the same id', () async {
    await start();
    await loseAnswer();
    answer();
    await buy();
    expect(sentIds()[0], sentIds()[1]);
  });

  test('also after a restart', () async {
    await start();
    await loseAnswer();
    final first = sentIds().single;
    await restart();
    await buy();
    expect(sentIds(), [first]);
  });

  test('an answered request is followed by a new id', () async {
    await start();
    await buy();
    await buy();
    app.server.on(route, (_) => refuse(409, 'insufficient_stock'));
    await expectLater(buy(), throwsCode(ErrorCode.insufficientStock));
    answer();
    await buy();
    expect(sentIds().toSet(), hasLength(4));
  });

  /// Answers `GET /v1/orders/:id` for the id sent first.
  void earlier(Reply Function(String id) reply) {
    final id = sentIds().first! as String;
    app.server.on('GET /v1/orders/$id', (_) => reply(id));
  }

  test('another quantity returns the order already made', () async {
    await start();
    await loseAnswer();
    final first = sentIds().single;
    await restart();
    app.server.on('GET /v1/orders/$first', (_) => ok(orderJson('$first')));
    final order = await buy(12);
    expect(order.id, first);
    expect(order.quantityKg, 10);
    expect(app.server.count(route), 0);

    // It is answered now, so the next one is new.
    await buy(12);
    expect(sentIds().single, isNot(first));
  });

  test('another quantity is sent if the first never arrived', () async {
    await start();
    await loseAnswer();
    earlier((_) => refuse(404, 'not_found'));
    answer();
    final order = await buy(12);
    expect(sentIds(), hasLength(2));
    expect(order.id, sentIds()[1]);
    expect(sentIds()[0], isNot(sentIds()[1]));
  });

  test('another quantity without internet keeps the first id', () async {
    await start();
    await loseAnswer();
    app.server.isOffline = true;
    await expectLater(buy(12), throwsCode(ErrorCode.offline));
    app.server.isOffline = false;
    answer();
    await buy();
    expect(sentIds(), hasLength(2));
    expect(sentIds()[0], sentIds()[1]);
  });

  test('a day later it asks first what became of the request', () async {
    for (final (status, isNew) in [('expired', true), ('accepted', false)]) {
      await start();
      await loseAnswer();
      app.now = app.now.add(const Duration(hours: 24));
      earlier((id) => ok(orderJson(id, status: status)));
      answer();
      final order = await buy();
      expect(sentIds(), hasLength(isNew ? 2 : 1), reason: status);
      expect(order.id == sentIds()[0], !isNew, reason: status);
    }
  });

  test('once seen in My orders, buying again is a new request', () async {
    await start();
    await loseAnswer();
    final id = sentIds().single! as String;
    app.server.on(
      'GET /v1/orders',
      (_) => ok(page([orderJson(id, status: 'declined')])),
    );
    await app.container.read(serverOrdersProvider.future);
    answer();
    await buy();
    expect(sentIds().toSet(), hasLength(2));
  });

  test('a double tap sends one request', () async {
    await start();
    final hold = Completer<void>();
    app.server.on(route, (call) async {
      await hold.future;
      return ok(orderJson(call.body['id']! as String), 201);
    });
    final both = Future.wait([buy(), buy()]);
    await settle();
    hold.complete();
    final orders = await both;
    expect(orders[0].id, orders[1].id);
    expect(app.server.count(route), 1);
  });

  test('checks amount, stock and date before sending', () async {
    await start();
    for (final amount in [0.0, -1.0, 1.005, 100000.01]) {
      await expectLater(buy(amount), throwsCode(ErrorCode.validationFailed));
    }
    await expectLater(buy(40.01), throwsCode(ErrorCode.insufficientStock));
    await expectLater(
      buy(10, listing({'availableUntil': '2026-12-22'})),
      throwsCode(ErrorCode.listingUnavailable),
    );
    expect(app.server.count(route), 0);
  });

  test('a repeat is sent even if the first try used up the stock', () async {
    await start();
    await loseAnswer();
    answer();
    await buy(10, listing({'quantityRemainingKg': 0, 'status': 'sold_out'}));
    expect(sentIds()[0], sentIds()[1]);
  });

  test('sign out forgets it, and another user never repeats it', () async {
    await start();
    await loseAnswer();
    await app.container.read(sessionProvider.notifier).signOut();
    expect(
      app.local.files.keys.where((n) => n.startsWith('request_')),
      isEmpty,
    );

    await start();
    await loseAnswer();
    final first = sentIds().single;
    await start(
      over: TestApp(secure: app.secure, local: app.local),
      user: 'u2',
    );
    await buy();
    expect(sentIds().single, isNot(first));
  });
}
