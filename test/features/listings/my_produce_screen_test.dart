import 'dart:async';
import 'dart:typed_data';

import 'package:aayo_kishan/core/providers.dart';
import 'package:aayo_kishan/features/listings/data/listings_repository.dart';
import 'package:aayo_kishan/features/listings/screens/my_produce_screen.dart';
import 'package:aayo_kishan/features/listings/widgets/farmer_listing_card.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import 'farmer_screen_host.dart';

const _mine = 'GET /v1/listings/mine';
const _create = 'POST /v1/listings';

Map<String, Object?> _listing(
  String id,
  String status, {
  int pending = 0,
  String until = '2026-12-30',
}) => {
  ...myListingJson(id),
  'status': status,
  'pendingRequests': pending,
  'availableUntil': until,
};

final _all = [
  _listing('m1', 'active', pending: 3, until: '2026-12-24'),
  _listing('m2', 'active'),
  _listing('m3', 'active', until: '2026-12-20'),
  _listing('m4', 'sold_out'),
  _listing('m5', 'closed'),
  _listing('m6', 'hidden'),
];

Future<void> _queue(FarmerHost host, {DateTime? until}) => host.app.container
    .read(postQueueProvider)
    .add(
      'u1',
      NewListing(
        id: 'q1',
        produceTypeId: 2,
        quantityKg: 25,
        pricePerKg: 60,
        district: 'Kavre',
        municipality: 'Panauti',
        location: null,
        availableUntil: until ?? DateTime(2026, 12, 26),
      ),
      Uint8List.fromList([1]),
    );

void main() {
  setUpAll(loadFonts);

  testWidgets('shows what is on sale apart from what is not', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    host.app.server.on(_mine, (_) => ok(page(_all)));
    await host.open(const MyProduceScreen(), size: const Size(360, 2600));

    expect(find.byType(FarmerListingCard), findsNWidgets(2));
    expect(find.byType(FarmerPastListingCard), findsNWidgets(4));
    expect(find.text('On sale: 2'), findsOneWidget);
    expect(find.text('Rs 80 / kg'), findsNWidgets(2));
    expect(find.text('40 kg left · Until tomorrow'), findsOneWidget);
    for (final status in [
      'Date passed',
      'Sold out',
      'Closed',
      'Removed by the Kisan team',
    ]) {
      expect(find.text(status), findsOneWidget);
    }
    await expectAccessible(tester);

    await host.tapText('New requests: 3');
    expect(find.text('at /farmer/requests'), findsOneWidget);
    await host.close();
    handle.dispose();
  });

  testWidgets('stops selling only after a yes', (tester) async {
    final host = FarmerHost(tester);
    var status = 'active';
    host.app.server
      ..on(_mine, (_) => ok(page([_listing('m1', status)])))
      ..on('POST /v1/listings/m1/close', (_) {
        status = 'closed';
        return ok(null, 204);
      });
    await host.open(const MyProduceScreen());

    await host.tapText('Stop selling');
    await host.tapText('Back');
    expect(host.app.server.count('POST /v1/listings/m1/close'), 0);

    await host.tapText('Stop selling');
    await host.tapText('Stop selling');
    expect(host.app.server.count('POST /v1/listings/m1/close'), 1);
    expect(find.text('Closed'), findsOneWidget);
    await host.close();
  });

  testWidgets('says so when the server will not stop the sale', (tester) async {
    final host = FarmerHost(tester);
    host.app.server
      ..on(_mine, (_) => ok(page([_listing('m1', 'active')])))
      ..on('POST /v1/listings/m1/close', (_) => refuse(500, 'internal'));
    await host.open(const MyProduceScreen());
    await host.tapText('Stop selling');
    await host.tapText('Stop selling');
    expect(find.text(host.l10n.errorInternal), findsOneWidget);
    expect(find.text('On sale'), findsOneWidget);
    await host.close();
  });

  testWidgets('empty: says how to start and opens the form', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    host.app.server.on(_mine, (_) => ok(page([])));
    await host.open(const MyProduceScreen());
    expect(find.text('Nothing listed yet'), findsOneWidget);
    await expectAccessible(tester);
    await host.tapText('Add produce');
    expect(find.text('at /farmer/produce/new'), findsOneWidget);
    await host.close();
    handle.dispose();
  });

  testWidgets('loading, then an error with a way to try again', (tester) async {
    final host = FarmerHost(tester);
    final hold = Completer<Reply>();
    host.app.server.on(_mine, (_) => hold.future);
    await host.open(const MyProduceScreen(), settled: false);
    await tester.pump();
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);

    hold.complete(refuse(500, 'internal'));
    await host.settle();
    expect(find.text(host.l10n.errorInternal), findsOneWidget);

    host.app.server.on(_mine, (_) => ok(page([_listing('m1', 'active')])));
    await host.tapText('Try again');
    expect(find.text('Tomato'), findsOneWidget);
    await host.close();
  });

  testWidgets('a waiting listing posts when the internet is back', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    host.app.server
      ..on(_mine, (_) => ok(page([])))
      ..on(
        'POST /v1/photos',
        (_) => ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201),
      )
      ..on(_create, (call) => ok({'id': call.body['id']}, 201));
    await host.open(const MyProduceScreen());
    host.app.server.isOffline = true;
    await _queue(host);
    host.app.network.controller.add(false);
    await host.settle();
    expect(find.text('Potato'), findsOneWidget);
    expect(find.text('Posts when you are online'), findsOneWidget);
    expect(find.text('No internet'), findsOneWidget);

    final hold = Completer<Reply>();
    host.app.server
      ..isOffline = false
      ..on(_create, (_) => hold.future);
    host.app.network.controller.add(true);
    await host.settle();
    expect(find.text('Posting'), findsOneWidget);
    expect(find.text('Remove'), findsNothing);

    host.app.server.on(_mine, (_) => ok(page([_listing('q1', 'active')])));
    hold.complete(ok({'id': 'q1'}, 201));
    await host.settle();
    expect(find.text('Posted'), findsOneWidget);
    expect(find.byType(FarmerListingCard), findsOneWidget);
    await host.close();
  });

  testWidgets('a refused listing says why, and can be retried or removed', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    host.app.server
      ..on(_mine, (_) => ok(page([])))
      ..on(
        'POST /v1/photos',
        (_) => ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201),
      )
      ..on(_create, (_) => refuse(400, 'validation_failed'));
    await host.open(const MyProduceScreen());
    await _queue(host);
    host.app.network.controller.add(true);
    await host.settle();
    expect(find.text('Not posted'), findsOneWidget);
    expect(find.text(host.l10n.errorValidationFailed), findsOneWidget);
    await expectAccessible(tester);

    final before = host.app.server.count(_create);
    await host.tapText('Try again');
    expect(host.app.server.count(_create), before + 1);

    await host.tapText('Remove');
    await host.tapText('Remove');
    expect(find.text('Not posted'), findsNothing);
    expect(find.text('Nothing listed yet'), findsOneWidget);
    await host.close();
    handle.dispose();
  });

  testWidgets('a listing whose day has passed can only be removed', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    host.app.server.on(_mine, (_) => refuse(500, 'internal'));
    await host.open(const MyProduceScreen());
    await _queue(host, until: DateTime(2026, 12, 20));
    host.app.network.controller.add(true);
    await host.settle();
    expect(find.text(host.l10n.errorDatePassed), findsOneWidget);
    // The one "Try again" belongs to the list that did not load.
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Remove'), findsOneWidget);
    await host.close();
  });

  testWidgets('loads the next page at the end', (tester) async {
    final host = FarmerHost(tester);
    host.app.server.on(
      _mine,
      (call) => call.query['cursor'] == null
          ? ok(page([_listing('m1', 'active')], 'c1'))
          : ok(page([_listing('m2', 'closed')])),
    );
    await host.open(const MyProduceScreen());
    expect(find.text('Closed', skipOffstage: false), findsOneWidget);
    await host.close();
  });

  testSmallPhones('My produce', (host, size, scale) async {
    host.app.server
      ..on(_mine, (_) => ok(page(_all)))
      ..on('POST /v1/photos', (_) => refuse(415, 'photo_type'));
    await host.open(const MyProduceScreen(), size: size, textScale: scale);
    await _queue(host);
    host.app.network.controller.add(true);
    await host.settle();
    expect(find.text(host.l10n.queueFailed), findsOneWidget);
    await host.tapText(host.l10n.closeListing);
    expect(find.text(host.l10n.closeListingConfirm), findsOneWidget);
  });
}
