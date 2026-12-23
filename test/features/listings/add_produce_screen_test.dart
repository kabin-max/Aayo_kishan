import 'dart:async';
import 'dart:convert';

import 'package:aayo_kishan/core/device/coarse_location.dart';
import 'package:aayo_kishan/features/listings/screens/add_produce_screen.dart';
import 'package:aayo_kishan/features/listings/state/listing_draft.dart';
import 'package:aayo_kishan/features/listings/state/listing_draft_controller.dart';
import 'package:aayo_kishan/features/listings/state/post_queue_controller.dart';
import 'package:aayo_kishan/features/listings/widgets/farmer_amount_sheet.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import 'farmer_screen_host.dart';

const _create = 'POST /v1/listings';

/// One white pixel.
final _photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8'
  '/x8AAwMCAO+ip1sAAAAASUVORK5CYII=',
);

final _manyTypes = {
  'items': [
    for (var id = 1; id <= 24; id++)
      {
        'id': id,
        'nameNe': 'रायोको साग $id',
        'nameEn': 'Mustard greens $id',
        'category': 'leafy',
        'iconUrl': null,
      },
  ],
};

void _answerPosts(FarmerHost host) {
  host.app.picker.photo = _photo;
  host.app.server
    ..on('GET /v1/listings/mine', (_) => ok(page([])))
    ..on(
      'POST /v1/photos',
      (_) => ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201),
    )
    ..on(_create, (call) => ok({'id': call.body['id']}, 201));
}

ListingDraft _draft(FarmerHost host) =>
    host.app.container.read(listingDraftProvider).requireValue;

/// The see-through button over a stepper's number.
Finder _number(String label) => find.bySemanticsLabel(label);

void main() {
  setUpAll(loadFonts);

  testWidgets('posts with a photo, a vegetable and a price', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    _answerPosts(host);
    await host.open(const AddProduceScreen());
    await host.tapText('Take photo');
    expect(find.text('Change photo'), findsOneWidget);
    await host.tapText('Potato');
    // The first tap gives a starting price, the next ones move it.
    expect(find.text('– Rs'), findsOneWidget);
    await host.tap(find.bySemanticsLabel('Higher price'));
    await host.tap(find.bySemanticsLabel('Higher price'));
    expect(find.text('55 Rs'), findsOneWidget);
    await host.tap(find.bySemanticsLabel('More kg'));
    expect(find.text('Panauti, Kavre'), findsOneWidget);
    await host.tapText('Post');

    final sent = host.app.server.calls.singleWhere((c) => c.route == _create);
    expect(sent.body, containsPair('produceTypeId', 2));
    expect(sent.body, containsPair('quantityKg', 15));
    expect(sent.body, containsPair('pricePerKg', 55));
    expect(sent.body, containsPair('availableUntil', '2026-12-26'));
    expect(find.text('at /farmer/produce'), findsOneWidget);
    await host.close();
    handle.dispose();
  });

  testWidgets('says what is missing beside each field', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    _answerPosts(host);
    await host.open(const AddProduceScreen(), size: const Size(360, 1800));
    expect(find.text('Add a photo.'), findsNothing);
    await host.tapText('Post');
    expect(find.text('Add a photo.'), findsOneWidget);
    expect(find.text('Choose the produce.'), findsOneWidget);
    expect(find.text('Enter the price.'), findsOneWidget);
    // Ten kilograms are filled in.
    expect(find.text('Enter the kg.'), findsNothing);
    expect(host.app.server.count(_create), 0);
    await expectAccessible(tester);

    await host.tapText('Tomato');
    expect(find.text('Choose the produce.'), findsNothing);
    await host.close();
    handle.dispose();
  });

  testWidgets('an exact number can be typed, also in Nepali digits', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester, language: 'ne');
    _answerPosts(host);
    await host.open(const AddProduceScreen());
    await host.tap(_number(host.l10n.priceType));
    await expectAccessible(tester);
    await tester.enterText(find.byType(TextField), '');
    await host.tapText(host.l10n.actionSave);
    expect(find.text(host.l10n.draftPriceInvalid), findsOneWidget);
    await tester.enterText(find.byType(TextField), '200000');
    await host.tapText(host.l10n.actionSave);
    expect(find.text(host.l10n.amountTooHigh), findsOneWidget);
    await tester.enterText(find.byType(TextField), '८२.५');
    await host.tapText(host.l10n.actionSave);
    expect(find.text('८२.५ रु'), findsOneWidget);
    expect(_draft(host).pricePerKg, 82.5);
    // The buttons go on from there in round numbers.
    await host.tap(find.bySemanticsLabel(host.l10n.priceLess));
    expect(_draft(host).pricePerKg, 80);
    await host.close();
    handle.dispose();
  });

  test('typing keeps to digits and two decimals', () {
    String typed(String before, String after, {bool nepali = false}) =>
        AmountInputFormatter(nepali: nepali)
            .formatEditUpdate(
              TextEditingValue(text: before),
              TextEditingValue(text: after),
            )
            .text;
    expect(typed('12', '12a'), '12');
    expect(typed('1.25', '1.255'), '1.25');
    expect(typed('1', '1,'), '1.');
    expect(typed('', '45', nepali: true), '४५');
    expect(toLatinDigits('४५.५'), '45.5');
  });

  testWidgets('place and date change in one sheet', (tester) async {
    final handle = tester.ensureSemantics();
    final host = FarmerHost(tester);
    _answerPosts(host);
    await host.open(const AddProduceScreen());
    await host.tapText('Change');
    await expectAccessible(tester);
    await host.tapText('Until tomorrow');
    await tester.enterText(find.byType(TextField).first, '');
    await host.settle();
    expect(find.text('Fill this in.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Banepa');
    await host.settle();
    await host.tapText('Another date');
    await tester.pumpAndSettle();
    await tester.tap(find.text('30'));
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await host.tapText('Save');
    await tester.pumpAndSettle();
    expect(find.text('Banepa, Kavre'), findsOneWidget);
    expect(find.text('Until December 30'), findsOneWidget);
    await host.close();
    handle.dispose();
  });

  testWidgets('the pickup point is marked by itself, and stays removed', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    _answerPosts(host);
    await host.open(const AddProduceScreen());
    expect(find.text('Pickup point marked'), findsOneWidget);
    expect(_draft(host).location, (lat: 27.62, lng: 85.54));

    await host.tapText('Remove this point');
    expect(find.text('Pickup point marked'), findsNothing);
    expect(_draft(host).location, isNull);
    final saved = ListingDraft.fromJson(_draft(host).toJson(), null);
    expect(saved.locatesItself, isFalse);
    await host.close();
  });

  testWidgets('the pickup point is optional, and can be marked again', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    _answerPosts(host);
    host.app.location.problem = LocationProblem.imprecise;
    await host.open(const AddProduceScreen());
    expect(find.text(host.l10n.locationPrivacy), findsOneWidget);
    expect(find.text(host.l10n.locationImprecise), findsOneWidget);
    expect(_draft(host).location, isNull);

    host.app.location.problem = null;
    await host.tapText('Mark where I am now');
    expect(find.text(host.l10n.locationImprecise), findsNothing);
    expect(find.text('Pickup point marked'), findsOneWidget);
    expect(find.text('Mark it again'), findsOneWidget);
    expect(_draft(host).location, (lat: 27.62, lng: 85.54));
    await host.close();
  });

  testWidgets('keeps the form after leaving the screen', (tester) async {
    final host = FarmerHost(tester);
    _answerPosts(host);
    await host.open(const AddProduceScreen());
    await host.tapText('Potato');
    await host.tap(find.byIcon(Icons.arrow_back_rounded));
    expect(find.text('at /farmer/produce'), findsOneWidget);
    expect(_draft(host).produceTypeId, 2);
    await host.close();
  });

  testWidgets('without internet it is saved to post later', (tester) async {
    final host = FarmerHost(tester);
    _answerPosts(host);
    await host.open(const AddProduceScreen());
    await host.tapText('Take photo');
    await host.tapText('Potato');
    await host.tap(find.byIcon(Icons.add_rounded).last);
    host.app.server.isOffline = true;
    host.app.network.controller.add(false);
    await host.settle();
    expect(find.text(host.l10n.queueOfflineForm), findsOneWidget);
    await host.tapText('Post');
    expect(find.text(host.l10n.queueSavedOffline), findsOneWidget);
    expect(
      host.app.container.read(postQueueStateProvider).entries,
      hasLength(1),
    );
    await host.close();
  });

  testWidgets('vegetables: loading, error, and the rest behind one tap', (
    tester,
  ) async {
    final host = FarmerHost(tester);
    _answerPosts(host);
    final hold = Completer<Reply>();
    await host.open(
      const AddProduceScreen(),
      beforeShow: () =>
          host.app.server.on('GET /v1/produce-types', (_) => hold.future),
    );
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    hold.complete(refuse(500, 'internal'));
    await host.settle();
    expect(find.text(host.l10n.errorInternal), findsOneWidget);

    host.app.server.on('GET /v1/produce-types', (_) => ok(_manyTypes));
    await host.tapText('Try again');
    expect(find.text('Mustard greens 7'), findsNothing);
    await host.tapText('More vegetables');
    await host.tapText('Mustard greens 24');
    expect(_draft(host).produceTypeId, 24);
    await host.close();
  });

  testSmallPhones('Add produce', (host, size, scale) async {
    _answerPosts(host);
    await host.open(
      const AddProduceScreen(),
      size: size,
      textScale: scale,
      beforeShow: () =>
          host.app.server.on('GET /v1/produce-types', (_) => ok(_manyTypes)),
    );
    await host.tapText(host.l10n.postListing);
    await host.tapText(host.l10n.locationAgain);
    await host.tapText(host.l10n.produceShowAll);
    await host.tapText(host.l10n.photoTake);
    await host.tapText(host.l10n.actionChange);
    expect(find.text(host.l10n.dateOther), findsOneWidget);
  });
}
