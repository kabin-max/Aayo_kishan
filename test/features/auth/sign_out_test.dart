import 'dart:async';
import 'dart:convert';

import 'package:aayo_kishan/core/background_work.dart';
import 'package:aayo_kishan/core/providers.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

const refresh = 'POST /v1/auth/refresh';
const logout = 'POST /v1/auth/logout';
const register = 'PUT /v1/device-tokens';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TestApp app;
  late FakePush push;

  Future<void> start({TestApp? over}) async {
    app = over ?? TestApp();
    push = FakePush();
    app.push = push;
    app.server
      ..on(register, (_) => ok(null, 204))
      ..on('GET /v1/listings/mine', (_) => ok(page([])));
    await app.startSignedIn();
    app.container.listen(backgroundWorkProvider, (_, _) {});
    await settle();
  }

  Future<void> signOut() =>
      app.container.read(sessionProvider.notifier).signOut();

  /// Another person signs in on the same phone.
  Future<void> signInNext() async {
    app.server
      ..on('GET /v1/profile', (_) => ok(profileJson(id: 'u2')))
      ..on(
        'POST /v1/auth/verify',
        (_) => ok(
          sessionJson(
            access: 'b1',
            refresh: 's1',
            profile: profileJson(id: 'u2'),
          ),
        ),
      );
    await app.container.read(sessionProvider.notifier).verify((
      id: 'ch2',
      phone: '+9779800000002',
    ), '123456');
  }

  Object? waiting() {
    final saved = app.secure.values['ending_sessions'];
    return saved == null ? null : jsonDecode(saved);
  }

  Future<void> reconnect() async {
    app.server.isOffline = false;
    push.isOffline = false;
    app.network.controller.add(true);
    await settle();
  }

  test('online, the server ends the session and nothing is kept', () async {
    await start();
    await signOut();
    await settle();
    expect(app.server.calls.last.route, logout);
    expect(app.server.calls.last.token, 'a1');
    expect(app.server.count(refresh), 0);
    expect(waiting(), isNull);
    expect(push.deleted, 1);
    expect(app.picker.cleared, 1);
    expect(app.secure.values, isEmpty);
  });

  test('a server that does not answer never delays it', () async {
    await start();
    app.server.on(logout, (_) => Completer<Reply>().future);
    await signOut().timeout(const Duration(seconds: 1));
    expect(app.session, isA<SignedOut>());
    expect(waiting(), ['r1']);
  });

  test('offline, it is finished once the internet is back', () async {
    await start();
    app.server.isOffline = true;
    push.isOffline = true;
    await signOut();
    await settle();
    expect(app.session, isA<SignedOut>());
    // Only the refresh token and a mark for the push address.
    expect(waiting(), ['r1']);
    expect(
      app.secure.values.keys,
      unorderedEquals(['ending_sessions', 'push_to_delete']),
    );

    app.server
      ..on(refresh, (call) {
        expect(call.body, {'refreshToken': 'r1'});
        return ok(sessionJson(access: 'a2', refresh: 'r2'));
      })
      ..on(logout, (call) {
        expect(call.token, 'a2');
        expect(waiting(), ['r2'], reason: 'saved before it is used');
        return ok(null, 204);
      });
    await reconnect();
    expect(app.server.calls.last.route, logout);
    expect(app.secure.values, isEmpty);
    expect(push.deleted, 1);
  });

  test('also after a restart', () async {
    await start();
    app.server.isOffline = true;
    await signOut();
    await settle();

    final again = TestApp(secure: app.secure, local: app.local);
    again.server
      ..on(refresh, (_) => ok(sessionJson(access: 'a2', refresh: 'r2')))
      ..on(logout, (_) => ok(null, 204));
    await again.start();
    again.container.listen(backgroundWorkProvider, (_, _) {});
    await settle();
    expect(again.server.count(logout), 1);
    expect(again.secure.values, isEmpty);
    expect(again.session, isA<SignedOut>());
  });

  test('a session the server already ended is forgotten', () async {
    await start();
    app.server.isOffline = true;
    await signOut();
    await settle();
    app.server.on(refresh, (_) => refuse(401, 'invalid_refresh_token'));
    await reconnect();
    expect(waiting(), isNull);
    expect((app.session as SignedOut).expired, isFalse);
  });

  test('a lost answer to the refresh keeps the token', () async {
    await start();
    app.server.isOffline = true;
    await signOut();
    await settle();
    app.server.on(refresh, (call) => throw noInternet(call.options));
    await reconnect();
    expect(waiting(), ['r1']);
  });

  test('it never touches the next person', () async {
    await start();
    app.server.isOffline = true;
    push.isOffline = true;
    await signOut();
    await settle();
    app.server
      ..isOffline = false
      ..on(refresh, (call) {
        expect(call.body, {'refreshToken': 'r1'});
        return refuse(401, 'invalid_refresh_token');
      });
    await signInNext();
    await settle();
    await reconnect();

    expect(app.session.profile!.id, 'u2');
    expect(app.container.read(tokenStoreProvider).current!.access, 'b1');
    expect(waiting(), isNull);
    // The address now belongs to them, so it is not deleted any more.
    expect(push.deleted, 0);
    expect(app.secure.values, isNot(contains('push_to_delete')));
    final last = app.server.calls.lastWhere((c) => c.route == register);
    expect(last.token, 'b1');
  });

  test('the next person registers the new push address', () async {
    await start();
    await signOut();
    await signInNext();
    await settle();
    expect(push.deleted, 1);
    final last = app.server.calls.lastWhere((c) => c.route == register);
    expect(last.token, 'b1');
    expect(last.body['token'], 'push-2');
  });

  test('two sign outs in a row are both finished', () async {
    await start();
    app.server.isOffline = true;
    await signOut();
    await settle();
    app.server.isOffline = false;
    final hold = Completer<void>();
    app.server.on(refresh, (_) async {
      await hold.future;
      return refuse(401, 'invalid_refresh_token');
    });
    await settle();
    app.network.controller.add(true);
    await signInNext();
    await signOut();
    await settle();
    expect(waiting(), ['r1', 's1']);
    hold.complete();
    await settle();
    expect(waiting(), isNull);
    final ended = app.server.calls.where((c) => c.route == logout);
    expect(ended.last.token, 'b1');
  });
}
