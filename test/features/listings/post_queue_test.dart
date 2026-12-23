import 'dart:async';
import 'dart:typed_data';

import 'package:aayo_kishan/core/api/api_client.dart';
import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/core/api/token_store.dart';
import 'package:aayo_kishan/features/listings/data/listings_repository.dart';
import 'package:aayo_kishan/features/listings/data/post_queue.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';

/// A phone that is switched off: everything written after [dead] is lost.
class CrashingStore extends MemoryLocalStore {
  bool dead = false;

  @override
  Future<void> write(
    String name,
    Uint8List bytes, {
    bool onlyIfExists = false,
  }) async {
    if (dead) return Completer<void>().future;
    return super.write(name, bytes, onlyIfExists: onlyIfExists);
  }

  @override
  Future<void> delete(String name) async {
    if (dead) return Completer<void>().future;
    return super.delete(name);
  }
}

void main() {
  late CrashingStore store;
  late FakeServer server;
  late TokenStore tokens;
  late DateTime now;

  /// What the server has, by listing id, as its database would keep it.
  late Map<String, Object?> posted;

  PostQueue open() {
    final api = ApiClient(config: testConfig, tokens: tokens, adapter: server);
    return PostQueue(
      store: store,
      photos: PhotosRepository(api),
      listings: ListingsRepository(api),
      now: () => now,
    );
  }

  /// A new app process over the same files.
  PostQueue restart() {
    store = CrashingStore()..files.addAll(store.files);
    return open();
  }

  NewListing listing(String id) => NewListing(
    id: id,
    produceTypeId: 1,
    quantityKg: 40,
    pricePerKg: 80,
    district: 'Kavre',
    municipality: 'Panauti',
    location: null,
    availableUntil: DateTime(2026, 12, 30),
  );
  final photo = Uint8List.fromList([1, 2, 3]);

  setUp(() {
    store = CrashingStore();
    server = FakeServer();
    tokens = signedInTokens(MemorySecureStore());
    now = DateTime(2026, 12, 23, 10);
    posted = {};
    server
      ..on(
        'POST /v1/photos',
        (_) => ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201),
      )
      ..on('POST /v1/listings', (call) {
        posted.putIfAbsent(call.body['id']! as String, () => call.body);
        return ok({'id': call.body['id']}, 201);
      });
  });

  test('posts the photo, then the listing, and forgets both', () async {
    final queue = open();
    final ids = <String>[];
    queue.posted.listen(ids.add);
    await queue.add('u1', listing('l1'), photo);
    await queue.process('u1');
    await settle();

    expect(posted['l1'], {
      'id': 'l1',
      'produceTypeId': 1,
      'quantityKg': 40.0,
      'pricePerKg': 80.0,
      'district': 'Kavre',
      'municipality': 'Panauti',
      'availableUntil': '2026-12-30',
      'photoKey': 'u1/p.jpg',
    });
    expect(ids, ['l1']);
    expect(store.files, isEmpty);
  });

  test('a crash after the server saved it posts it exactly once', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    server.on('POST /v1/listings', (call) {
      posted.putIfAbsent(call.body['id']! as String, () => call.body);
      store.dead = true;
      return ok({'id': call.body['id']}, 201);
    });
    unawaited(queue.process('u1'));
    await settle();
    expect(posted, hasLength(1));

    server.on('POST /v1/listings', (call) {
      posted.putIfAbsent(call.body['id']! as String, () => call.body);
      return ok({'id': call.body['id']}, 201);
    });
    final after = restart();
    expect(await after.entries('u1'), hasLength(1));
    await after.process('u1');

    expect(posted.keys, ['l1']);
    expect(server.count('POST /v1/listings'), 2);
    expect(server.count('POST /v1/photos'), 1);
    expect(store.files, isEmpty);
  });

  test('a crash after the photo upload still posts once', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    server.on('POST /v1/photos', (_) {
      store.dead = true;
      return ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201);
    });
    unawaited(queue.process('u1'));
    await settle();
    expect(posted, isEmpty);

    server.on(
      'POST /v1/photos',
      (_) => ok({'photoKey': 'u1/p2.jpg', 'photoUrl': ''}, 201),
    );
    await restart().process('u1');
    expect(posted.keys, ['l1']);
  });

  test('a lost answer is retried later without a new upload', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    server.on('POST /v1/listings', (call) {
      posted[call.body['id']! as String] = call.body;
      throw noInternet(call.options);
    });
    await queue.process('u1');
    final waiting = (await queue.entries('u1')).single;
    expect(waiting.attempts, 1);
    expect(waiting.photoKey, 'u1/p.jpg');
    expect(waiting.failure, isNull);

    server.on('POST /v1/listings', (_) => ok({'id': 'l1'}, 201));
    await queue.process('u1');
    expect(server.count('POST /v1/listings'), 1, reason: 'still waiting');

    now = now.add(const Duration(seconds: 13));
    await queue.process('u1');
    expect(await queue.entries('u1'), isEmpty);
    expect(posted, hasLength(1));
    expect(server.count('POST /v1/photos'), 1);
  });

  test('waits longer each time, up to a limit', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    server.isOffline = true;
    final waits = <int>[];
    for (var i = 0; i < 12; i++) {
      await queue.process('u1');
      final next = queue.nextAttempt(await queue.entries('u1'))!;
      waits.add(next.difference(now).inSeconds);
      now = next;
    }
    expect(waits.first, inInclusiveRange(8, 12));
    expect(waits[3], inInclusiveRange(64, 96));
    expect(waits.last, inInclusiveRange(1440, 2160));
  });

  test('coming back online skips the wait', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    server.isOffline = true;
    await queue.process('u1');
    server.isOffline = false;
    await queue.process('u1', ignoreWait: true);
    expect(posted.keys, ['l1']);
  });

  test('two runs at the same time post once', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    await Future.wait([queue.process('u1'), queue.process('u1')]);
    expect(server.count('POST /v1/listings'), 1);
  });

  test('a listing added during a run is posted too', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    final hold = Completer<void>();
    server.on('POST /v1/photos', (_) async {
      await hold.future;
      return ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201);
    });
    final first = queue.process('u1');
    await settle();
    now = now.add(const Duration(seconds: 1));
    await queue.add('u1', listing('l2'), photo);
    final second = queue.process('u1');
    hold.complete();
    await Future.wait([first, second]);
    expect(posted.keys, ['l1', 'l2']);
  });

  test('a refused listing waits for the user, others go on', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    now = now.add(const Duration(seconds: 1));
    await queue.add('u1', listing('l2'), photo);
    server.on('POST /v1/listings', (call) {
      if (call.body['id'] == 'l1') return refuse(400, 'validation_failed');
      posted['l2'] = call.body;
      return ok({'id': 'l2'}, 201);
    });
    await queue.process('u1');
    await queue.process('u1', ignoreWait: true);
    expect(posted.keys, ['l2']);
    expect(server.count('POST /v1/listings'), 2);
    expect(
      (await queue.entries('u1')).single.failure,
      ErrorCode.validationFailed,
    );

    server.on('POST /v1/listings', (_) => ok({'id': 'l1'}, 201));
    await queue.retry('l1');
    await queue.process('u1');
    expect(store.files, isEmpty);
  });

  test('a listing whose date passed while offline is not sent', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    now = DateTime.utc(2026, 12, 30, 18, 15); // the 31st in Nepal
    await queue.process('u1');
    expect((await queue.entries('u1')).single.failure, ErrorCode.datePassed);
    expect(server.calls, isEmpty);
  });

  test('a lost answer is confirmed even after the date', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    server.on('POST /v1/listings', (call) => throw noInternet(call.options));
    await queue.process('u1');
    now = DateTime.utc(2027);
    server.on('POST /v1/listings', (_) => ok({'id': 'l1'}, 201));
    await queue.process('u1');
    expect(await queue.entries('u1'), isEmpty);
  });

  test('a missing photo is reported', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    store.files.remove('queue_l1.jpg');
    await queue.process('u1');
    expect((await queue.entries('u1')).single.failure, ErrorCode.photoMissing);
  });

  test('cannot be discarded while being sent', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    final hold = Completer<void>();
    server.on('POST /v1/photos', (_) async {
      await hold.future;
      return ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201);
    });
    final run = queue.process('u1');
    await settle();
    expect(await queue.discard('l1'), isFalse);
    hold.complete();
    await run;

    server.isOffline = true;
    await queue.add('u1', listing('l2'), photo);
    await queue.process('u1');
    expect(await queue.discard('l2'), isTrue);
    expect(store.files, isEmpty);
  });

  test(
    'signing out during an upload posts nothing and leaves nothing',
    () async {
      final queue = open();
      await queue.add('u1', listing('l1'), photo);
      final hold = Completer<void>();
      server.on('POST /v1/photos', (_) async {
        await hold.future;
        return ok({'photoKey': 'u1/p.jpg', 'photoUrl': ''}, 201);
      });
      final run = queue.process('u1');
      await settle();
      await tokens.clear();
      await store.deleteWhere((_) => true);
      hold.complete();
      await run;
      expect(posted, isEmpty);
      expect(store.files, isEmpty);
    },
  );

  test('never posts for another account', () async {
    final queue = open();
    await queue.add('u1', listing('l1'), photo);
    await queue.process('u2');
    expect(posted, isEmpty);
    await queue.keepOnly('u2');
    expect(store.files, isEmpty);
  });

  test('a damaged entry does not block the others', () async {
    final queue = open();
    await store.writeJson('queue_bad.json', {'userId': 'u1'});
    await store.write('queue_worse.json', Uint8List.fromList([0]));
    await queue.add('u1', listing('l1'), photo);
    await queue.process('u1');
    expect(posted.keys, ['l1']);
  });
}
