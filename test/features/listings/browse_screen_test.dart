import 'dart:async';

import 'package:aayo_kishan/core/device/coarse_location.dart';
import 'package:aayo_kishan/core/router/routes.dart';
import 'package:aayo_kishan/core/widgets/produce_photo.dart';
import 'package:aayo_kishan/features/listings/screens/listing_detail_screen.dart';
import 'package:aayo_kishan/features/listings/widgets/buyer_listing_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/buyer_app.dart';
import '../../support/fakes.dart';
import '../../support/json.dart';

const feed = 'GET /v1/listings';

void main() {
  setUpAll(loadKisanFonts);

  Map<String, String> lastQuery(BuyerApp buyer) =>
      buyer.server.calls.lastWhere((c) => c.route == feed).query;

  testWidgets('shows a listing and opens it with the same photo', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final buyer = BuyerApp(tester);
    buyer.server
      ..on(
        feed,
        (_) => ok(
          page([
            {...listingJson('l1'), 'distanceKm': 6},
          ]),
        ),
      )
      ..on('GET /v1/listings/l1', (_) => ok(listingJson('l1')));
    await buyer.open(Routes.browse);
    expect(find.text('Kavre · जुनसुकै दूरी'), findsOneWidget);
    expect(find.text('रु ८०.५ / के.जी.'), findsOneWidget);
    expect(find.text('४.५'), findsOneWidget);
    expect(find.textContaining('Panauti, Kavre · ४०'), findsOneWidget);
    await buyer.meetsGuidelines();

    await tester.tap(find.byType(BuyerListingCard));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // One photo flies while both screens leave its place empty.
    expect(find.byType(ProducePhoto), findsOneWidget);
    await buyer.settle();
    expect(find.byType(ListingDetailScreen), findsOneWidget);
    handle.dispose();
  });

  testWidgets('loads more while scrolling, and retries after an error', (
    tester,
  ) async {
    final buyer = BuyerApp(tester);
    var fails = true;
    buyer.server.on(feed, (call) {
      if (call.query['cursor'] == null) {
        return ok(page([listingJson('l1'), listingJson('l2')], 'c2'));
      }
      return fails
          ? refuse(500, 'internal')
          : ok(page([listingJson('l3', nameEn: 'Last')]));
    });
    await buyer.open(Routes.browse, language: 'en');
    await buyer.scrollThrough();
    expect(find.text(english.errorInternal), findsOneWidget);
    expect(buyer.server.count(feed), 2);
    fails = false;
    await buyer.tapText(english.actionRetry);
    await buyer.scrollThrough();
    expect(find.text('Last'), findsOneWidget);
    expect(buyer.server.count(feed), 3);
  });

  testWidgets('search without a match offers a way out', (tester) async {
    final buyer = BuyerApp(tester);
    buyer.server.on(
      feed,
      (call) => ok(page([if (call.query.isEmpty) listingJson('l1')])),
    );
    await buyer.open(Routes.browse);
    await buyer.tapText(nepali.categoryLeafy);
    expect(lastQuery(buyer), {'category': 'leafy'});
    await tester.enterText(find.byType(TextField), 'xyz');
    await buyer.settle();
    expect(lastQuery(buyer), {'q': 'xyz', 'category': 'leafy'});
    expect(find.text('xyz · सागपात'), findsOneWidget);
    expect(find.text(nepali.browseNoMatch), findsOneWidget);

    await buyer.tapText(nepali.browseShowAll);
    expect(find.byType(BuyerListingCard), findsOneWidget);
    expect(find.text('xyz'), findsNothing);
    expect(lastQuery(buyer), isEmpty);
  });

  testWidgets('the distance needs the location, and says when it is off', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final buyer = BuyerApp(tester);
    buyer.server.on(feed, (_) => ok(page([listingJson('l1')])));
    buyer.app.location.problem = LocationProblem.off;
    await buyer.open(Routes.browse);
    await buyer.tap(find.byIcon(Icons.expand_more_rounded));
    await buyer.meetsGuidelines();
    await buyer.tapText('१० कि.मी. भित्र');
    expect(find.text(nepali.locationOff), findsOneWidget);

    buyer.app.location.problem = null;
    await buyer.tapText('१० कि.मी. भित्र');
    expect(find.text('नजिकै · १० कि.मी. भित्र'), findsOneWidget);
    expect(lastQuery(buyer), {
      'lat': '27.62',
      'lng': '85.54',
      'radiusKm': '10',
    });
    await buyer.tap(find.byIcon(Icons.expand_more_rounded));
    await buyer.tapText(nepali.anyDistance);
    expect(lastQuery(buyer), isEmpty);
    handle.dispose();
  });

  testWidgets('without internet shows the saved list, then the new one', (
    tester,
  ) async {
    final buyer = BuyerApp(tester);
    buyer.server.on(feed, (_) => ok(page([listingJson('l1')])));
    await buyer.open(Routes.browse);
    buyer.server.isOffline = true;
    buyer.app.network.controller.add(false);
    await tester.fling(
      find.byType(BuyerListingCard),
      const Offset(0, 400),
      1500,
    );
    await buyer.settle();
    await buyer.settle();
    expect(find.byType(BuyerListingCard), findsOneWidget);
    expect(find.textContaining('को सूची'), findsOneWidget);

    buyer.server.isOffline = false;
    buyer.app.network.controller.add(true);
    await buyer.settle();
    expect(find.textContaining('को सूची'), findsNothing);
  });

  testWidgets('shows loading, then an error that can be retried', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final buyer = BuyerApp(tester);
    final hold = Completer<Reply>();
    buyer.server.on(feed, (_) => hold.future);
    await buyer.open(Routes.browse);
    expect(find.byType(BuyerListingSkeleton), findsWidgets);
    expect(find.bySemanticsLabel(nepali.loading), findsOneWidget);
    hold.complete(refuse(500, 'internal'));
    await buyer.settle();
    expect(find.text(nepali.errorInternal), findsOneWidget);
    await buyer.meetsGuidelines();

    buyer.server.on(feed, (_) => ok(page([])));
    await buyer.tapText(nepali.actionRetry);
    expect(find.text(nepali.browseEmpty), findsOneWidget);
    expect(find.text(nepali.browseEmptyBody), findsOneWidget);
    await buyer.meetsGuidelines();
    handle.dispose();
  });

  testSmallPhone('the feed, distances and no match fit', (phone) async {
    final buyer = phone.buyer;
    buyer.server.on(
      feed,
      (call) => ok(
        page([
          if (call.query['category'] == null)
            {
              ...listingJson('l1', nameEn: 'Broad leaf mustard greens'),
              'nameNe': 'चम्सुरको ताजा सागपात',
              'municipality': 'Mahalaxmi Metropolitan',
              'distanceKm': 12.34,
              'pricePerKg': 100000,
              'quantityRemainingKg': 99999.5,
            },
        ]),
      ),
    );
    await phone.open(Routes.browse);
    await buyer.scrollThrough();
    buyer.router.go(Routes.orders);
    buyer.server.on('GET /v1/orders', (_) => ok(page([])));
    await buyer.settle();
    buyer.router.go(Routes.browse);
    await buyer.settle();
    await buyer.tap(find.byIcon(Icons.expand_more_rounded));
    await buyer.scrollThrough();
    buyer.router.pop();
    await buyer.settle();
    await buyer.tapText(phone.l10n.categoryLeafy);
    await buyer.scrollThrough();
    expect(find.text(phone.l10n.browseNoMatch), findsOneWidget);
  });
}
