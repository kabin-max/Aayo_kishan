import 'dart:async';
import 'dart:typed_data';

import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/core/background_work.dart';
import 'package:aayo_kishan/core/device/photo_picker.dart';
import 'package:aayo_kishan/features/listings/data/listing.dart';
import 'package:aayo_kishan/features/listings/state/listing_draft.dart';
import 'package:aayo_kishan/features/listings/state/listing_draft_controller.dart';
import 'package:aayo_kishan/features/listings/state/my_listings_controller.dart';
import 'package:aayo_kishan/features/listings/state/post_queue_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestApp app;

  Future<void> start({TestApp? over}) async {
    app = over ?? TestApp();
    app.server
      ..on('GET /v1/listings/mine', (_) => ok(page([myListingJson('m1')])))
      ..on(
        'POST /v1/photos',
        (_) => ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201),
      )
      ..on('POST /v1/listings', (call) => ok({'id': call.body['id']}, 201));
    await app.startSignedIn();
    app.container
      ..listen(backgroundWorkProvider, (_, _) {})
      ..listen(listingDraftProvider, (_, _) {});
  }

  ListingDraftController draft() =>
      app.container.read(listingDraftProvider.notifier);
  PostQueueState queue() => app.container.read(postQueueStateProvider);

  Future<void> fill() async {
    await draft().addPhoto(PhotoSource.camera);
    await draft().addLocation();
    await draft().edit(
      (d) => d.copyWith(produceTypeId: 1, quantityKg: 40, pricePerKg: 80),
    );
  }

  test(
    'starts with the farmer\'s own place and says what is missing',
    () async {
      await start();
      final fresh = await app.container.read(listingDraftProvider.future);
      expect(fresh.district, 'Kavre');
      expect(fresh.availableUntil, DateTime(2026, 12, 26));
      expect(await draft().submit(), {
        DraftProblem.photo,
        DraftProblem.produce,
        DraftProblem.quantity,
        DraftProblem.price,
      });
      await draft().edit(
        (d) =>
            d.copyWith(availableUntil: DateTime(2026, 12, 22), district: ' '),
      );
      expect(
        await draft().submit(),
        containsAll([DraftProblem.date, DraftProblem.place]),
      );
    },
  );

  test('a slow pickup point does not end up in the next listing', () async {
    await start();
    await draft().addPhoto(PhotoSource.camera);
    await draft().edit(
      (d) => d.copyWith(produceTypeId: 1, quantityKg: 40, pricePerKg: 80),
    );
    final hold = app.location.hold = Completer<void>();
    final locating = draft().addLocation();
    await pumpEventQueue();
    expect(await draft().submit(), isEmpty);
    hold.complete();
    await locating;
    final next = await app.container.read(listingDraftProvider.future);
    expect(next.location, isNull);
  });

  test('checks the limits before saving', () async {
    await start();
    await fill();
    await draft().edit(
      (d) => d.copyWith(
        quantityKg: 100000.01,
        pricePerKg: 100001,
        availableUntil: DateTime(2027, 12, 24),
        district: 'a' * 81,
      ),
    );
    expect(await draft().submit(), {
      DraftProblem.quantityTooHigh,
      DraftProblem.priceTooHigh,
      DraftProblem.dateTooFar,
      DraftProblem.placeTooLong,
    });
    await draft().edit(
      (d) => d.copyWith(
        quantityKg: 100000,
        pricePerKg: 100000,
        availableUntil: ListingDraft.lastDay(app.now),
        district: 'a' * 80,
      ),
    );
    expect(await draft().submit(), isEmpty);
  });

  test('uses the date in Nepal, not on the phone', () {
    final late = DateTime.utc(2026, 12, 23, 18, 15);
    ListingDraft until(int day) =>
        ListingDraft(id: 'x', availableUntil: DateTime(2026, 12, day));
    expect(until(23).problems(late), contains(DraftProblem.date));
    expect(until(24).problems(late), isNot(contains(DraftProblem.date)));
  });

  test('registers the push address at each start and when online', () async {
    for (var i = 0; i < 2; i++) {
      final over = TestApp()..push = FakePush();
      over.server.on('PUT /v1/device-tokens', (_) => refuse(500, 'internal'));
      await start(over: over);
      // Tests replace the handler only after the first try has failed.
      await until(() => over.server.count('PUT /v1/device-tokens') == 1);
      await settle();
      over.server.on('PUT /v1/device-tokens', (_) => ok(null, 204));
      over.network.controller.add(true);
      await until(() => over.server.count('PUT /v1/device-tokens') == 2);
      await settle();
      over.network.controller.add(true);
      await settle();
      expect(over.server.count('PUT /v1/device-tokens'), 2);
    }
  });

  test('posts once on a double tap, then refreshes My produce', () async {
    await start();
    app.container.listen(myListingsProvider, (_, _) {});
    final mine = await app.container.read(myListingsProvider.future);
    expect(mine.items.single.status, ListingStatus.soldOut);
    await fill();
    await Future.wait([draft().submit(), draft().submit()]);
    await until(() => app.server.count('GET /v1/listings/mine') == 2);

    expect(app.server.count('POST /v1/listings'), 1);
    final sent = app.server.calls.singleWhere(
      (c) => c.route == 'POST /v1/listings',
    );
    expect(sent.body, containsPair('lat', 27.62));
    expect(sent.body, containsPair('lng', 85.54));
    expect(queue().entries, isEmpty);
    expect(app.container.read(listingDraftProvider).requireValue.photo, isNull);
  });

  test('without internet it is saved, and posts when back online', () async {
    await start();
    await fill();
    app.server.isOffline = true;
    expect(await draft().submit(), isEmpty);
    await until(() => queue().entries.any((e) => e.attempts > 0));
    expect(queue().entries.single.failure, isNull);

    app.server.isOffline = false;
    app.network.controller.add(true);
    await until(() => queue().entries.isEmpty);
    expect(app.server.count('POST /v1/listings'), 1);
  });

  test('a refused listing can be removed', () async {
    await start();
    app.server.on('POST /v1/listings', (_) => refuse(403, 'wrong_role'));
    await fill();
    await draft().submit();
    await until(() => queue().entries.any((e) => e.failure != null));
    expect(queue().entries.single.failure, ErrorCode.wrongRole);
    final id = queue().entries.single.id;
    await app.container.read(postQueueStateProvider.notifier).discard(id);
    await until(() => queue().entries.isEmpty);
  });

  test('the form survives Android closing the app', () async {
    await start();
    await fill();
    final id = app.container.read(listingDraftProvider).requireValue.id;

    final again = TestApp(secure: app.secure, local: app.local);
    again.picker.lost = Uint8List.fromList([9]);
    await start(over: again);
    final saved = await app.container.read(listingDraftProvider.future);
    expect(saved.id, id);
    expect(saved.quantityKg, 40);
    expect(saved.location, (lat: 27.62, lng: 85.54));
    await draft().recoverPhoto();
    expect(app.container.read(listingDraftProvider).requireValue.photo, [9]);
  });

  test('a form already in the queue does not come back', () async {
    await start();
    await fill();
    final files = Map.of(app.local.files);
    app.server.isOffline = true;
    await draft().submit();

    // The app stopped after queueing but before clearing the form.
    final local = MemoryLocalStore()
      ..files.addAll(files)
      ..files.addAll(app.local.files);
    final again = TestApp(secure: app.secure, local: local);
    again.server.isOffline = true;
    await start(over: again);
    final fresh = await app.container.read(listingDraftProvider.future);
    expect(fresh.photo, isNull);
  });

  test('stops selling and reloads', () async {
    await start();
    app.container.listen(myListingsProvider, (_, _) {});
    await app.container.read(myListingsProvider.future);
    app.server.on('POST /v1/listings/m1/close', (_) => ok(null, 204));
    await app.container.read(myListingsProvider.notifier).close('m1');
    await app.container.read(myListingsProvider.future);
    expect(app.server.count('GET /v1/listings/mine'), 2);
  });

  test('registers the push address after sign in', () async {
    final push = FakePush();
    final over = TestApp()..push = push;
    over.server.on('PUT /v1/device-tokens', (_) => ok(null, 204));
    await start(over: over);
    push.changes.add('push-2');
    await until(() => over.server.count('PUT /v1/device-tokens') == 2);
  });
}
