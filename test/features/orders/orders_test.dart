import 'dart:async';

import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/features/listings/data/reports_repository.dart';
import 'package:aayo_kishan/features/orders/data/order.dart';
import 'package:aayo_kishan/features/orders/state/order_actions.dart';
import 'package:aayo_kishan/features/orders/state/orders_controller.dart';
import 'package:aayo_kishan/core/providers.dart';
import 'package:aayo_kishan/features/profile/data/profile.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

void main() {
  late TestApp app;

  Future<void> start([String role = 'farmer']) async {
    app = TestApp();
    app.server
      ..on(
        'GET /v1/orders',
        (_) => ok(page([orderJson('o1'), orderJson('o2')])),
      )
      ..on('GET /v1/orders/o1', (_) => ok(orderJson('o1')));
    await app.startSignedIn(role: role);
    app.container
      ..listen(ordersProvider, (_, _) {})
      ..listen(orderProvider('o1'), (_, _) {});
    await app.container.read(serverOrdersProvider.future);
    await app.container.read(serverOrderProvider('o1').future);
  }

  OrderActions actions() => app.container.read(orderActionsProvider.notifier);
  Order inList(String id) => app.container
      .read(ordersProvider)
      .requireValue
      .items
      .singleWhere((o) => o.id == id);
  Order detail() => app.container.read(orderProvider('o1')).requireValue;

  Matcher throwsCode(ErrorCode code) =>
      throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

  test('shows the answer at once, then the server\'s order', () async {
    await start();
    final hold = Completer<void>();
    app.server.on('POST /v1/orders/o1/accept', (_) async {
      await hold.future;
      return ok(
        orderJson('o1', status: 'accepted', version: 1, withContact: true),
      );
    });

    final run = actions().run('o1', OrderAction.accept);
    final second = actions().run('o1', OrderAction.decline);
    expect(inList('o1').status, OrderStatus.accepted);
    expect(detail().status, OrderStatus.accepted);
    expect(detail().contact, isNull);
    expect(inList('o2').status, OrderStatus.requested);

    hold.complete();
    await Future.wait([run, second]);
    expect(detail().contact!.phone, '+9779811111111');
    expect(inList('o1').contact, isNotNull);
    expect(app.container.read(orderActionsProvider), isEmpty);
  });

  for (final action in OrderAction.values) {
    test('${action.name} is undone when the server refuses', () async {
      await start();
      final before = action.from.name;
      app.server
        ..on(
          'GET /v1/orders',
          (_) => ok(page([orderJson('o1', status: before)])),
        )
        ..on('GET /v1/orders/o1', (_) => ok(orderJson('o1', status: before)));
      await app.container.read(serverOrdersProvider.notifier).refresh();
      app.container.invalidate(serverOrderProvider('o1'));
      await app.container.read(serverOrderProvider('o1').future);

      app.server.on(
        'POST /v1/orders/o1/${action.name}',
        (_) => refuse(500, 'internal'),
      );
      final run = actions().run('o1', action);
      expect(inList('o1').status, action.to);
      await expectLater(run, throwsCode(ErrorCode.internal));
      expect(inList('o1').status, action.from);
      expect(detail().status, action.from);
    });
  }

  test('after a refusal it shows what really happened', () async {
    await start();
    app.server
      ..on('POST /v1/orders/o1/accept', (_) => refuse(409, 'invalid_status'))
      ..on(
        'GET /v1/orders/o1',
        (_) => ok(orderJson('o1', status: 'cancelled', version: 1)),
      );
    await expectLater(
      actions().run('o1', OrderAction.accept),
      throwsCode(ErrorCode.invalidStatus),
    );
    await until(() => inList('o1').status == OrderStatus.cancelled);
    expect(detail().status, OrderStatus.cancelled);
  });

  test('an older list does not undo a newer answer', () async {
    await start();
    final hold = Completer<void>();
    app.server
      ..on('GET /v1/orders', (_) async {
        await hold.future;
        return ok(page([orderJson('o1'), orderJson('o2')]));
      })
      ..on(
        'POST /v1/orders/o1/decline',
        (_) => ok(orderJson('o1', status: 'declined', version: 1)),
      );
    final refresh = app.container.read(serverOrdersProvider.notifier).refresh();
    await settle();
    await actions().run('o1', OrderAction.decline);
    hold.complete();
    await refresh;
    expect(inList('o1').status, OrderStatus.declined);
  });

  test('the phone number goes away when the order is completed', () async {
    await start();
    app.server.on(
      'GET /v1/orders/o1',
      (_) => ok(orderJson('o1', status: 'accepted', withContact: true)),
    );
    app.container.invalidate(serverOrderProvider('o1'));
    await app.container.read(serverOrderProvider('o1').future);
    expect(detail().contact, isNotNull);

    app.server.on(
      'POST /v1/orders/o1/complete',
      (_) => ok(orderJson('o1', status: 'completed', version: 1)),
    );
    final run = actions().run('o1', OrderAction.complete);
    expect(detail().contact, isNull, reason: 'already while sending');
    await run;
    expect(detail().contact, isNull);
    expect(detail().status, OrderStatus.completed);
  });

  test('a review counts even if its first answer was lost', () async {
    await start('consumer');
    app.server.on(
      'POST /v1/orders/o1/review',
      (_) => refuse(409, 'already_reviewed'),
    );
    await actions().review(detail(), 5, comment: ' ');
    expect(app.server.calls.last.body, {'rating': 5});
    expect(detail().reviewed, isTrue);
  });

  test('offers only allowed actions', () {
    final order = Order.fromJson(orderJson('o1'));
    final open = DateTime.utc(2026, 12, 23, 12);
    final late = DateTime.utc(2026, 12, 24, 3);
    expect(order.actionsFor(UserRole.farmer, open), {
      OrderAction.accept,
      OrderAction.decline,
    });
    expect(order.actionsFor(UserRole.consumer, open), {OrderAction.cancel});
    expect(order.statusAt(late), OrderStatus.expired);
    expect(order.actionsFor(UserRole.farmer, late), isEmpty);
    final done = Order.fromJson(orderJson('o1', status: 'completed'));
    expect(done.canReview(UserRole.consumer), isTrue);
    expect(done.canReview(UserRole.farmer), isFalse);
  });

  test('reviews and reports are checked before sending', () async {
    await start('consumer');
    await settle();
    final before = app.server.calls.length;
    final reports = app.container.read(reportsRepositoryProvider);
    final invalid = throwsCode(ErrorCode.validationFailed);
    await expectLater(actions().review(detail(), 6), invalid);
    await expectLater(
      actions().review(detail(), 5, comment: 'a' * 1001),
      invalid,
    );
    await expectLater(reports.send(ReportTarget.user, 'c1', ' '), invalid);
    expect(app.server.calls.length, before);
  });

  test('sends a report', () async {
    await start();
    app.server.on('POST /v1/reports', (_) => ok({'id': 'x'}, 201));
    await app.container
        .read(reportsRepositoryProvider)
        .send(ReportTarget.user, 'c1', 'abuse');
    expect(app.server.calls.last.body, {
      'targetType': 'user',
      'targetId': 'c1',
      'reason': 'abuse',
    });
  });
}
