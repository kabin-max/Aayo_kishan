import 'dart:async';

import 'package:aayo_kishan/core/router/routes.dart';
import 'package:aayo_kishan/core/widgets/skeleton.dart';
import 'package:aayo_kishan/features/listings/widgets/buyer_quantity_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/buyer_app.dart';
import '../../support/fakes.dart';
import '../../support/json.dart';

const detail = 'GET /v1/listings/l1';

void main() {
  setUpAll(loadKisanFonts);

  Future<BuyerApp> open(
    WidgetTester tester, [
    Map<String, Object?> changes = const {},
  ]) async {
    final buyer = BuyerApp(tester);
    buyer.server
      ..on('GET /v1/listings', (_) => ok(page([])))
      ..on(detail, (_) => ok({...listingJson('l1'), ...changes}));
    // Tall enough to show everything without scrolling.
    await buyer.open(Routes.listing('l1'), size: const Size(360, 1000));
    return buyer;
  }

  test('reads typed kilograms', () {
    expect(parseQuantity(' २.५ '), 2.5);
    expect(parseQuantity('12.25'), 12.25);
    expect(parseQuantity('1,000'), 1000);
    expect(parseQuantity('.5'), 0.5);
    for (final wrong in ['', '.', '0', '-1', '2,5', '1.234', '100001', 'a']) {
      expect(parseQuantity(wrong), isNull, reason: wrong);
    }
  });

  testWidgets('chooses a quantity and requests to buy', (tester) async {
    final handle = tester.ensureSemantics();
    final buyer = await open(tester);
    buyer.server.on(
      'POST /v1/orders',
      (call) =>
          ok({...orderJson('o1'), 'quantityKg': call.body['quantityKg']}, 201),
    );
    expect(find.text('४० के.जी. बाँकी'), findsOneWidget);
    expect(find.text('डिसेम्बर ३० सम्म'), findsOneWidget);
    expect(find.text(nepali.phoneAfterAccept), findsOneWidget);
    expect(find.text('रु ८०.५'), findsOneWidget);
    await buyer.meetsGuidelines();

    await buyer.tap(find.byIcon(Icons.add_rounded));
    expect(find.text('रु १६१'), findsOneWidget);
    await buyer.tapText(nepali.buyTypeKg);
    await buyer.meetsGuidelines();
    await tester.enterText(find.byType(TextField), '४१');
    await buyer.tapText(nepali.actionSave);
    expect(find.text('४० के.जी. मात्र बाँकी छ।'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '२.५');
    await buyer.tapText(nepali.actionSave);
    expect(find.text('रु २०१.२५'), findsOneWidget);

    await buyer.tapText(nepali.requestToBuy);
    final sent = buyer.server.calls.singleWhere(
      (c) => c.route == 'POST /v1/orders',
    );
    expect(sent.body['quantityKg'], 2.5);
    expect(sent.body.containsKey('pricePerKg'), isFalse);
    expect(find.text('order o1'), findsOneWidget);
    expect(find.text(nepali.requestSent), findsOneWidget);
    handle.dispose();
  });

  testWidgets('says so when an earlier order comes back', (tester) async {
    final buyer = await open(tester);
    buyer.server.on(
      'POST /v1/orders',
      (_) => ok(orderJson('o9', status: 'accepted'), 201),
    );
    await buyer.tapText(nepali.requestToBuy);
    expect(find.text('order o9'), findsOneWidget);
    expect(find.text(nepali.requestEarlier), findsOneWidget);
  });

  testWidgets('a refused request loads the listing again', (tester) async {
    final buyer = await open(tester);
    buyer.server
      ..on('POST /v1/orders', (_) => refuse(409, 'insufficient_stock'))
      ..on(
        detail,
        (_) => ok({...listingJson('l1'), 'quantityRemainingKg': 0.5}),
      );
    await buyer.tapText(nepali.requestToBuy);
    expect(find.text(nepali.errorInsufficientStock), findsOneWidget);
    expect(find.text('०.५ के.जी. बाँकी'), findsOneWidget);
    // The quantity follows what is left.
    expect(find.text('रु ४०.२५'), findsOneWidget);
  });

  testWidgets('a second tap while sending does nothing', (tester) async {
    final buyer = await open(tester);
    final hold = Completer<Reply>();
    buyer.server.on('POST /v1/orders', (_) => hold.future);
    await buyer.tapText(nepali.requestToBuy);
    await buyer.tapText(nepali.requestToBuy);
    await tester.tapAt(tester.getCenter(find.byIcon(Icons.add_rounded)));
    await buyer.settle();
    expect(find.text('रु ८०.५'), findsOneWidget);
    hold.complete(refuse(500, 'internal'));
    await buyer.settle();
    expect(buyer.server.count('POST /v1/orders'), 1);
    expect(find.text(nepali.errorInternal), findsOneWidget);
  });

  for (final (reason, changes) in [
    (nepali.listingSoldOut, {'status': 'sold_out', 'quantityRemainingKg': 0}),
    (nepali.listingClosed, {'status': 'closed'}),
    (nepali.listingPast, {'availableUntil': '2026-12-22'}),
  ]) {
    testWidgets('explains why it cannot be bought: $reason', (tester) async {
      final handle = tester.ensureSemantics();
      final buyer = await open(tester, changes);
      expect(find.text(reason), findsOneWidget);
      expect(find.text(nepali.errorListingUnavailable), findsOneWidget);
      expect(find.text(nepali.requestToBuy), findsNothing);
      await buyer.meetsGuidelines();
      await buyer.tapText(nepali.goToBrowse);
      expect(find.text(nepali.browseEmpty), findsOneWidget);
      handle.dispose();
    });
  }

  testWidgets('loading, error, and a listing that is gone', (tester) async {
    final handle = tester.ensureSemantics();
    final buyer = BuyerApp(tester);
    final hold = Completer<Reply>();
    buyer.server
      ..on('GET /v1/listings', (_) => ok(page([])))
      ..on(detail, (_) => hold.future);
    await buyer.open(Routes.listing('l1'));
    expect(find.byType(Skeleton), findsWidgets);
    expect(find.text(nepali.requestToBuy), findsNothing);
    hold.complete(refuse(500, 'internal'));
    await buyer.settle();
    expect(find.text(nepali.errorInternal), findsOneWidget);
    await buyer.meetsGuidelines();

    buyer.server.on(detail, (_) => refuse(404, 'not_found'));
    await buyer.tapText(nepali.actionRetry);
    expect(find.text(nepali.listingGone), findsOneWidget);
    await buyer.meetsGuidelines();
    await buyer.tapText(nepali.goToBrowse);
    expect(find.text(nepali.browseEmpty), findsOneWidget);
    handle.dispose();
  });

  testWidgets('reports the listing', (tester) async {
    final buyer = await open(tester);
    await buyer.tap(find.byIcon(Icons.flag_outlined));
    expect(find.text(nepali.reportReasonLabel), findsOneWidget);
  });

  testSmallPhone('the listing and typing a quantity fit', (phone) async {
    final buyer = phone.buyer;
    buyer.server
      ..on('GET /v1/listings', (_) => ok(page([])))
      ..on(
        detail,
        (_) => ok({
          ...listingJson('l1', nameEn: 'Broad leaf mustard greens'),
          'nameNe': 'चम्सुरको ताजा सागपात',
          'farmerName': 'Ram Bahadur Tamang Shrestha',
          'pricePerKg': 100000,
          'quantityRemainingKg': 99999.5,
          'distanceKm': 12.34,
          'farmerRating': null,
        }),
      );
    await phone.open(Routes.listing('l1'));
    await buyer.scrollThrough();
    final type = find.text(phone.l10n.buyTypeKg);
    await buyer.tester.dragUntilVisible(
      type,
      find.byType(ListView),
      const Offset(0, 80),
    );
    await buyer.tester.ensureVisible(type);
    await buyer.settle();
    await buyer.tap(type);
    await buyer.tester.enterText(find.byType(TextField), '99999.6');
    await buyer.tapText(phone.l10n.actionSave);
    expect(buyer.tester.takeException(), isNull);
    await buyer.tester.enterText(find.byType(TextField), '99999.5');
    await buyer.tapText(phone.l10n.actionSave);
    await buyer.scrollThrough();
  });
}
