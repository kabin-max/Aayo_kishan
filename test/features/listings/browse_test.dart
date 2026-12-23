import 'dart:async';

import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:aayo_kishan/features/listings/data/listing.dart';
import 'package:aayo_kishan/features/listings/data/produce_type.dart';
import 'package:aayo_kishan/features/listings/state/browse_controller.dart';
import 'package:aayo_kishan/features/listings/state/browse_filters.dart';
import 'package:aayo_kishan/features/listings/state/listing_detail_controller.dart';
import 'package:aayo_kishan/features/listings/state/produce_types.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

const feed = 'GET /v1/listings';

void main() {
  late TestApp app;

  setUp(() async {
    app = TestApp();
    app.server.on(feed, (_) => ok(page([listingJson('l1')])));
    await app.startSignedIn(role: 'consumer');
    app.container.listen(browseProvider, (_, _) {});
  });

  BrowseController browse() => app.container.read(browseProvider.notifier);
  BrowseFiltersController filters() =>
      app.container.read(browseFiltersProvider.notifier);
  List<String> ids() => [
    for (final l in app.container.read(browseProvider).requireValue.items) l.id,
  ];

  test('rounds money like the database', () {
    expect(orderTotal(10, 80), 800);
    expect(orderTotal(2.5, 33.33), 83.33);
    expect(orderTotal(0.5, 0.33), 0.17);
    expect(orderTotal(1.15, 100), 115);
    expect(orderTotal(1.45, 0.10), 0.15);
    expect(orderTotal(0.01, 0.01), 0);
    expect(orderTotal(100000, 100000), 10000000000);
  });

  test('a listing past its last day in Nepal is not available', () {
    Listing until(String date, {String status = 'active'}) => Listing.fromJson({
      ...listingJson('l1', availableUntil: date),
      'status': status,
    });
    final evening = DateTime.utc(2026, 12, 23, 18, 14); // 23:59 in Nepal
    final midnight = DateTime.utc(2026, 12, 23, 18, 15); // 00:00 on the 24th
    expect(until('2026-12-23').isAvailable(evening), isTrue);
    expect(until('2026-12-23').isAvailable(midnight), isFalse);
    expect(until('2026-12-24').isAvailable(midnight), isTrue);
    for (final status in ['hidden', 'closed', 'sold_out']) {
      final gone = until('2026-12-24', status: status);
      expect(gone.isAvailable(evening), isFalse, reason: status);
    }
    final mine = MyListing.fromJson({
      ...myListingJson('m1'),
      'availableUntil': '2026-12-23',
    });
    expect(mine.isPast(evening), isFalse);
    expect(mine.isPast(midnight), isTrue);
  });

  test('pages without repeating a listing', () async {
    app.server.on(feed, (call) {
      return call.query['cursor'] == null
          ? ok(page([listingJson('l1'), listingJson('l2')], 'c2'))
          : ok(page([listingJson('l2'), listingJson('l3')]));
    });
    await app.container.read(browseProvider.future);
    await Future.wait([browse().loadMore(), browse().loadMore()]);
    expect(ids(), ['l1', 'l2', 'l3']);
    expect(app.server.count(feed), 2);
    await browse().loadMore();
    expect(app.server.count(feed), 2);
  });

  test('a failed next page keeps the list and can be retried', () async {
    app.server.on(feed, (_) => ok(page([listingJson('l1')], 'c2')));
    await app.container.read(browseProvider.future);
    app.server.isOffline = true;
    await browse().loadMore();
    final failed = app.container.read(browseProvider).requireValue;
    expect(failed.loadMoreError, ErrorCode.offline);
    expect(ids(), ['l1']);

    app.server
      ..isOffline = false
      ..on(feed, (_) => ok(page([listingJson('l2')])));
    await browse().loadMore();
    expect(ids(), ['l1', 'l2']);
  });

  test('an old next page never lands in a new search', () async {
    final hold = Completer<void>();
    app.server.on(feed, (call) async {
      if (call.query['cursor'] != null) {
        await hold.future;
        return ok(page([listingJson('old')]));
      }
      return call.query['category'] == 'root'
          ? ok(page([listingJson('new')]))
          : ok(page([listingJson('l1')], 'c2'));
    });
    await app.container.read(browseProvider.future);
    final more = browse().loadMore();
    filters().showCategory(ProduceCategory.root);
    await app.container.read(browseProvider.future);
    hold.complete();
    await more;
    expect(ids(), ['new']);
  });

  test('sends the filters and logs a search once typing stops', () async {
    await app.container.read(browseProvider.future);
    await filters().showNearby();
    filters()
      ..search('tom')
      ..search('toma ');
    await Future<void>.delayed(
      BrowseFiltersController.typingPause + const Duration(milliseconds: 100),
    );
    await app.container.read(browseProvider.future);
    expect(app.server.calls.lastWhere((c) => c.route == feed).query, {
      'q': 'toma',
      'lat': '27.62',
      'lng': '85.54',
      'radiusKm': '25',
    });
    final events = app.server.calls.where((c) => c.route == 'POST /v1/events');
    expect(events.single.body, {
      'type': 'search',
      'produceTypeId': 1,
      'district': 'Kavre',
    });
  });

  test('without internet it shows the saved feed, filtered', () async {
    app.server.on(
      feed,
      (_) => ok(
        page([
          listingJson('l1'),
          listingJson('l2', nameEn: 'Potato', category: 'root'),
          listingJson('gone', availableUntil: '2026-12-22'),
        ]),
      ),
    );
    await app.container.read(browseProvider.future);
    await settle();

    app.server.isOffline = true;
    await browse().refresh();
    expect(ids(), ['l1', 'l2']);
    expect(
      app.container.read(browseProvider).requireValue.cachedAt,
      app.now.toLocal(),
    );
    filters().showCategory(ProduceCategory.root);
    await app.container.read(browseProvider.future);
    expect(ids(), ['l2']);
  });

  test('without internet or a saved feed it shows the error', () async {
    app.server.isOffline = true;
    app.container.invalidate(browseProvider);
    app.local.files.remove('cache_feed.json');
    await expectLater(
      app.container.read(browseProvider.future),
      throwsA(isA<ApiException>()),
    );
    app.server.isOffline = false;
    await browse().refresh();
    expect(ids(), ['l1']);
  });

  test('detail falls back to the feed and logs a view', () async {
    await app.container.read(browseProvider.future);
    app.server.on('GET /v1/listings/l1', (_) => ok(listingJson('l1')));
    app.container.listen(listingDetailProvider('l1'), (_, _) {});
    await app.container.read(listingDetailProvider('l1').future);
    await settle();
    expect(app.server.count('POST /v1/events'), 1);

    app.server.isOffline = true;
    app.container.invalidate(listingDetailProvider('l1'));
    final saved = await app.container.read(listingDetailProvider('l1').future);
    expect(saved.id, 'l1');
  });

  test('produce types stay available without internet', () async {
    await app.container.read(produceTypesProvider.future);
    app.server.isOffline = true;
    app.container.invalidate(produceTypesProvider);
    final types = await app.container.read(produceTypesProvider.future);
    expect(types.map((t) => t.name(nepali: true)), ['गोलभेँडा', 'आलु']);
  });

  test('sign out removes the saved feed', () async {
    await app.container.read(browseProvider.future);
    await settle();
    expect(app.local.files, contains('cache_feed.json'));
    await app.container.read(sessionProvider.notifier).signOut();
    await settle();
    expect(app.local.files, isNot(contains('cache_feed.json')));
  });
}
