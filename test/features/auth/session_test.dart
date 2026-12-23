import 'package:aayo_kishan/core/api/api_exception.dart';
import 'package:aayo_kishan/features/auth/data/phone_number.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:aayo_kishan/features/profile/data/profile.dart';
import 'package:aayo_kishan/features/profile/state/locale_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';

const challenge = (id: 'ch1', phone: '+9779800000001');

void main() {
  test('phone numbers', () {
    for (final input in [
      '9800000001',
      '980-000 0001',
      '+977 9800000001',
      '9779800000001',
      '९८०००००००१',
    ]) {
      expect(normalizePhone(input), '+9779800000001', reason: input);
    }
    for (final input in ['', '980000000', '8800000001', '98000000011', 'abc']) {
      expect(normalizePhone(input), isNull, reason: input);
    }
  });

  group('session', () {
    late TestApp app;
    late SessionController session;

    Future<void> startEmpty() async {
      app = TestApp();
      await app.start();
      session = app.container.read(sessionProvider.notifier);
    }

    Future<void> startSignedIn() async {
      app = TestApp();
      await app.startSignedIn();
      session = app.container.read(sessionProvider.notifier);
    }

    test('signs up a new farmer', () async {
      await startEmpty();
      expect(app.session, isA<SignedOut>());
      app.server
        ..on('POST /v1/auth/otp', (_) => ok({'challengeId': 'ch1'}))
        ..on('POST /v1/auth/verify', (_) => ok(sessionJson()))
        ..on('POST /v1/profile', (call) {
          expect(call.token, 'a1');
          expect(call.body['language'], 'ne');
          return ok(profileJson(), 201);
        });

      final sent = await session.sendCode('+9779800000001');
      await session.verify(sent, '१२३४५६');
      expect(app.server.calls.last.body, {
        'challengeId': 'ch1',
        'code': '123456',
        'deviceId': app.server.calls.first.body['deviceId'],
      });
      expect(app.session, isA<NeedsProfile>());
      final ids = app.server.calls.map((c) => c.body['deviceId']).toSet();
      expect(ids, hasLength(1));

      await session.createProfile(
        role: UserRole.farmer,
        fullName: ' Maya Tamang ',
        district: 'Kavre',
        municipality: 'Panauti',
      );
      expect(app.session.profile!.role, UserRole.farmer);
      expect(app.secure.values, contains('session'));
      // Tokens and phone numbers are only in secure storage.
      expect(app.local.files.keys, ['device_installed.json']);
    });

    test('finds a profile whose creation answer was lost', () async {
      await startEmpty();
      app.server
        ..on('POST /v1/auth/verify', (_) => ok(sessionJson()))
        ..on('POST /v1/profile', (_) => refuse(409, 'profile_exists'))
        ..on('GET /v1/profile', (_) => ok(profileJson()));
      await session.verify(challenge, '123456');
      await session.createProfile(
        role: UserRole.farmer,
        fullName: 'Maya',
        district: 'Kavre',
        municipality: 'Panauti',
      );
      expect(app.session, isA<SignedIn>());
    });

    test('the device token is kept per phone, through sign out', () async {
      await startEmpty();
      var given = 0;
      app.server
        ..on('POST /v1/auth/otp', (_) => ok({'challengeId': 'ch1'}))
        ..on(
          'POST /v1/auth/verify',
          (_) => ok({
            ...sessionJson(profile: profileJson()),
            'deviceToken': 'trust-${++given}',
          }),
        )
        ..on('POST /v1/auth/logout', (_) => ok(null, 204));
      Map<String, Object?> lastBody() => app.server.calls
          .lastWhere((c) => c.route == 'POST /v1/auth/otp')
          .body;

      final sent = await session.sendCode('+9779800000001');
      expect(lastBody().keys, isNot(contains('deviceToken')));
      await session.verify(sent, '123456');
      await session.signOut();
      expect(app.session, isA<SignedOut>());

      await session.sendCode('+9779800000002');
      expect(lastBody().keys, isNot(contains('deviceToken')));
      final again = await session.sendCode('+9779800000001');
      expect(lastBody()['deviceToken'], 'trust-1');
      await session.verify(again, '123456');
      await session.signOut();

      final restarted = TestApp(secure: app.secure, local: app.local);
      restarted.server.on(
        'POST /v1/auth/otp',
        (_) => ok({'challengeId': 'ch2'}),
      );
      await restarted.start();
      await restarted.container
          .read(sessionProvider.notifier)
          .sendCode('+9779800000001');
      final last = restarted.server.calls.lastWhere(
        (c) => c.route == 'POST /v1/auth/otp',
      );
      expect(last.body['deviceToken'], 'trust-2');
      // Only values in secure storage may hold phone numbers. Android does
      // not encrypt the keys.
      final names = [...app.local.files.keys, ...app.secure.values.keys];
      expect(names, everyElement(isNot(contains('98000'))));
      expect(
        names.where((n) => n.startsWith('device_token_')),
        everyElement(matches(RegExp(r'^device_token_[0-9a-f]{64}$'))),
      );
    });

    test('checks codes and names before sending', () async {
      await startEmpty();
      for (final code in ['', '12345', '1234567', '12a456']) {
        await expectLater(
          session.verify(challenge, code),
          throwsA(isA<ApiException>()),
        );
      }
      for (final name in [' ', 'a' * 81]) {
        await expectLater(
          session.createProfile(
            role: UserRole.farmer,
            fullName: name,
            district: 'Kavre',
            municipality: 'Panauti',
          ),
          throwsA(isA<ApiException>()),
        );
      }
      expect(app.server.calls, isEmpty);
    });

    test('a wrong code changes nothing', () async {
      await startEmpty();
      app.server.on('POST /v1/auth/verify', (_) => refuse(401, 'invalid_code'));
      await expectLater(
        session.verify(challenge, '000000'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.code,
            'code',
            ErrorCode.invalidCode,
          ),
        ),
      );
      expect(app.session, isA<SignedOut>());
      expect(app.server.count('POST /v1/auth/refresh'), 0);
    });

    test('starts signed in without internet', () async {
      app = TestApp();
      app.server.isOffline = true;
      await app.startSignedIn();
      await settle();
      expect(app.session.profile!.fullName, 'Maya Tamang');
    });

    test('a reinstall does not bring back an old sign in', () async {
      app = TestApp();
      app.secure.values['session'] = '{"accessToken":"a1","refreshToken":"r1"}';
      await app.start();
      expect(app.session, isA<SignedOut>());
      expect(app.secure.values, isEmpty);
    });

    test('an old sign in that cannot be deleted is not used', () async {
      app = TestApp();
      app.secure
        ..values['session'] = '{"accessToken":"a1","refreshToken":"r1"}'
        ..failWrites = true;
      await app.start();
      expect(app.session, isA<SignedOut>());
      expect(app.server.calls, isEmpty);
      expect(app.local.files, isEmpty);
    });

    test('sign out works without internet and clears the phone', () async {
      await startSignedIn();
      await session.changeLanguage('en');
      await app.local.writeJson('cache_feed.json', {});
      await app.local.writeJson('queue_l1.json', {});
      await app.local.writeJson('draft_listing.json', {});
      app.server.isOffline = true;

      await session.signOut();

      expect((app.session as SignedOut).expired, isFalse);
      expect(app.secure.values.keys, isNot(contains('session')));
      expect(app.secure.values.keys, isNot(contains('profile')));
      expect(
        app.local.files.keys,
        unorderedEquals(['device_installed.json', 'device_language.json']),
      );
    });

    test('sign out everywhere needs the server to confirm', () async {
      await startSignedIn();
      await settle();
      app.server.isOffline = true;
      await expectLater(
        session.signOutEverywhere(),
        throwsA(isA<ApiException>()),
      );
      expect(app.session, isA<SignedIn>());

      app.server
        ..isOffline = false
        ..on('POST /v1/auth/logout-all', (_) => ok(null, 204));
      await session.signOutEverywhere();
      expect(app.session, isA<SignedOut>());
    });

    test('an ended session clears the cache but keeps unsent posts', () async {
      app = TestApp();
      await app.local.writeJson('cache_feed.json', {});
      await app.local.writeJson('queue_l1.json', {});
      app.server.on(
        'POST /v1/auth/refresh',
        (_) => refuse(401, 'invalid_refresh_token'),
      );
      await app.startSignedIn();
      app.server.on('GET /v1/profile', (_) => refuse(401, 'unauthenticated'));
      final session = app.container.read(sessionProvider.notifier);
      await session.reloadProfile();
      await until(() => app.session is SignedOut);

      expect((app.session as SignedOut).expired, isTrue);
      expect(app.local.files.keys, isNot(contains('cache_feed.json')));
      expect(app.local.files.keys, contains('queue_l1.json'));
    });

    test('language is Nepali first, and the choice is kept', () async {
      await startSignedIn();
      expect(app.container.read(localeProvider).languageCode, 'ne');
      app.server.isOffline = true;
      await session.changeLanguage('en');
      expect(app.container.read(localeProvider).languageCode, 'en');

      final again = TestApp(local: app.local);
      await again.start();
      expect(again.container.read(localeProvider).languageCode, 'en');
    });
  });
}
