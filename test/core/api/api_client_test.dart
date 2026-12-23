import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aayo_kishan/core/api/api_client.dart';
import 'package:aayo_kishan/core/api/api_config.dart';
import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/core/api/token_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

Matcher throwsCode(ErrorCode code) =>
    throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

void main() {
  late FakeServer server;
  late MemorySecureStore secure;
  late TokenStore tokens;
  late ApiClient api;

  setUp(() {
    server = FakeServer();
    secure = MemorySecureStore();
    tokens = signedInTokens(secure);
    api = ApiClient(config: testConfig, tokens: tokens, adapter: server);
  });

  /// Accepts only [valid].
  void protect(String route, String valid) => server.on(
    route,
    (call) => call.token == valid
        ? ok({'route': route})
        : refuse(401, 'unauthenticated'),
  );

  Future<Object?> get(String path) =>
      api.send('GET', path, decode: (json) => json['route']);

  test('one refresh serves requests that get 401 together', () async {
    protect('GET /v1/a', 'a2');
    protect('GET /v1/b', 'a2');
    protect('GET /v1/c', 'a2');
    server.on('POST /v1/auth/refresh', (call) async {
      expect(call.body, {'refreshToken': 'r1'});
      expect(call.token, isNull);
      await settle();
      return ok(sessionJson(access: 'a2', refresh: 'r2'));
    });

    final results = await Future.wait([get('v1/a'), get('v1/b'), get('v1/c')]);

    expect(results, ['GET /v1/a', 'GET /v1/b', 'GET /v1/c']);
    expect(server.count('POST /v1/auth/refresh'), 1);
    expect(tokens.current!.refresh, 'r2');
  });

  test('a late 401 for the old token uses the new one', () async {
    final slow = Completer<void>();
    server.on('GET /v1/slow', (call) async {
      if (call.token == 'a2') return ok({'route': 'slow'});
      await slow.future;
      return refuse(401, 'unauthenticated');
    });
    protect('GET /v1/a', 'a2');
    server.on(
      'POST /v1/auth/refresh',
      (_) => ok(sessionJson(access: 'a2', refresh: 'r2')),
    );

    final late = get('v1/slow');
    await get('v1/a');
    slow.complete();

    expect(await late, 'slow');
    expect(server.count('POST /v1/auth/refresh'), 1);
  });

  test('new tokens are on disk before any request uses them', () async {
    protect('GET /v1/a', 'a2');
    server.on(
      'POST /v1/auth/refresh',
      (_) => ok(sessionJson(access: 'a2', refresh: 'r2')),
    );
    final hold = secure.holdWrites = Completer<void>();

    final result = get('v1/a');
    await settle();
    expect(tokens.current!.access, 'a1');
    expect(server.calls.where((c) => c.token == 'a2'), isEmpty);

    hold.complete();
    await result;
    // After a restart, the used-up refresh token is not sent again.
    final restarted = TokenStore(secure);
    await restarted.load();
    expect(restarted.current!.refresh, 'r2');
  });

  test('used-up tokens do not stay on disk when saving fails', () async {
    protect('GET /v1/a', 'a2');
    server.on(
      'POST /v1/auth/refresh',
      (_) => ok(sessionJson(access: 'a2', refresh: 'r2')),
    );
    await settle();
    secure.failWrites = true;

    expect(await get('v1/a'), 'GET /v1/a');
    expect(secure.values, isNot(contains('session')));
  });

  test('a refused refresh ends the session once', () async {
    protect('GET /v1/a', 'never');
    protect('GET /v1/b', 'never');
    server.on(
      'POST /v1/auth/refresh',
      (_) => refuse(401, 'invalid_refresh_token'),
    );
    var expired = 0;
    api.onSessionExpired.listen((_) => expired++);

    await Future.wait([
      expectLater(get('v1/a'), throwsCode(ErrorCode.unauthenticated)),
      expectLater(get('v1/b'), throwsCode(ErrorCode.unauthenticated)),
    ]);
    await settle();

    expect(expired, 1);
    expect(tokens.current, isNull);
    expect(secure.values, isEmpty);
  });

  test('a lost refresh answer is asked again with the old token', () async {
    protect('GET /v1/a', 'a2');
    final sent = <Object?>[];
    server.on('POST /v1/auth/refresh', (call) {
      sent.add(call.body['refreshToken']);
      if (sent.length == 1) throw noInternet(call.options);
      return ok(sessionJson(access: 'a2', refresh: 'r3'));
    });
    await expectLater(get('v1/a'), throwsCode(ErrorCode.offline));
    expect(await get('v1/a'), 'GET /v1/a');
    expect(sent, ['r1', 'r1']);
    expect(tokens.current!.refresh, 'r3');
  });

  test('only a refused token ends the session', () async {
    protect('GET /v1/a', 'a2');
    var expired = 0;
    api.onSessionExpired.listen((_) => expired++);
    for (final answer in <Reply>[
      refuse(500, 'internal'),
      refuse(429, 'rate_limited'),
      (status: 401, body: 'a login page of the network'),
      ok('<html></html>'),
    ]) {
      server.on('POST /v1/auth/refresh', (_) => answer);
      await expectLater(get('v1/a'), throwsA(isA<ApiException>()));
    }
    await settle();
    expect(expired, 0);
    expect(tokens.current!.refresh, 'r1');
  });

  test('no internet during a refresh keeps the user signed in', () async {
    protect('GET /v1/a', 'a2');
    server.on(
      'POST /v1/auth/refresh',
      (call) => throw noInternet(call.options),
    );
    await expectLater(get('v1/a'), throwsCode(ErrorCode.offline));
    expect(tokens.current!.refresh, 'r1');
  });

  test('a new token that is also refused does not loop', () async {
    protect('GET /v1/a', 'never');
    server.on(
      'POST /v1/auth/refresh',
      (_) => ok(sessionJson(access: 'a2', refresh: 'r2')),
    );
    await expectLater(get('v1/a'), throwsCode(ErrorCode.unauthenticated));
    expect(server.count('GET /v1/a'), 2);
  });

  test('signing out during a refresh does not bring the tokens back', () async {
    protect('GET /v1/a', 'a2');
    final hold = Completer<void>();
    server.on('POST /v1/auth/refresh', (_) async {
      await hold.future;
      return ok(sessionJson(access: 'a2', refresh: 'r2'));
    });

    final result = expectLater(
      get('v1/a'),
      throwsCode(ErrorCode.unauthenticated),
    );
    await settle();
    await tokens.clear();
    hold.complete();
    await result;

    expect(tokens.current, isNull);
    expect(secure.values, isEmpty);
    expect(server.count('GET /v1/a'), 1);
  });

  test('an answer for the previous user is dropped', () async {
    final hold = Completer<void>();
    server.on('GET /v1/a', (_) async {
      await hold.future;
      return ok({'route': 'secret of user 1'});
    });
    final result = expectLater(
      get('v1/a'),
      throwsCode(ErrorCode.unauthenticated),
    );
    await settle();
    await tokens.signIn(const Tokens(access: 'b1', refresh: 's1'));
    hold.complete();
    await result;
  });

  test('a photo is sent again in full after a refresh', () async {
    server
      ..on('POST /v1/photos', (call) {
        final form = call.options.data as FormData;
        expect(form.files.single.key, 'file');
        expect(form.files.single.value.length, 3);
        return call.token == 'a2'
            ? ok({'photoKey': 'u1/x.jpg', 'photoUrl': ''}, 201)
            : refuse(401, 'unauthenticated');
      })
      ..on(
        'POST /v1/auth/refresh',
        (_) => ok(sessionJson(access: 'a2', refresh: 'r2')),
      );
    final key = await api.uploadPhoto(
      'v1/photos',
      Uint8List.fromList([1, 2, 3]),
      decode: (json) => json['photoKey'],
    );
    expect(key, 'u1/x.jpg');
  });

  test('every contract code becomes a typed error', () async {
    for (final code in ErrorCode.values) {
      if (code.wire.startsWith('app_')) continue;
      if (code == ErrorCode.unauthenticated) continue;
      server.on('GET /v1/a', (_) => refuse(409, code.wire));
      await expectLater(get('v1/a'), throwsCode(code));
    }
  });

  test('strange answers become an unknown error', () async {
    server.on('GET /v1/a', (_) => refuse(418, 'new_code'));
    await expectLater(get('v1/a'), throwsCode(ErrorCode.unknown));
    server.on('GET /v1/a', (_) => ok('<html>Hotel Wi-Fi login</html>'));
    await expectLater(get('v1/a'), throwsCode(ErrorCode.unknown));
  });

  test('errors never show the server message', () {
    expect(
      const ApiException(ErrorCode.internal, status: 500).toString(),
      'ApiException(internal, 500)',
    );
  });

  test('tokens survive a restart and damaged ones do not crash', () async {
    await settle();
    expect(jsonDecode(secure.values['session']!), {
      'accessToken': 'a1',
      'refreshToken': 'r1',
    });
    secure.values['session'] = 'broken';
    final restarted = TokenStore(secure);
    await restarted.load();
    expect(restarted.current, isNull);
  });

  test('only https addresses are allowed in release builds', () {
    expect(() => ApiConfig('http://api.test'), throwsStateError);
    expect(() => ApiConfig(''), throwsStateError);
    final config = ApiConfig('http://10.0.2.2:3000', allowHttp: true);
    expect(
      config.resolve('/photos/a.jpg').toString(),
      'http://10.0.2.2:3000/photos/a.jpg',
    );
    expect(
      config.resolve('https://cdn.test/a.jpg').toString(),
      'https://cdn.test/a.jpg',
    );
  });
}
