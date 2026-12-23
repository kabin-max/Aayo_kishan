import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:aayo_kishan/core/api/api_config.dart';
import 'package:aayo_kishan/core/api/api_client.dart';
import 'package:aayo_kishan/core/api/token_store.dart';
import 'package:aayo_kishan/core/device/coarse_location.dart';
import 'package:aayo_kishan/core/device/network_status.dart';
import 'package:aayo_kishan/core/device/photo_picker.dart';
import 'package:aayo_kishan/core/device/pickup_location.dart';
import 'package:aayo_kishan/core/providers.dart';
import 'package:aayo_kishan/core/push/push_service.dart';
import 'package:aayo_kishan/core/storage/local_store.dart';
import 'package:aayo_kishan/core/storage/secure_store.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'json.dart';

typedef Reply = ({int status, Object? body});

Reply ok(Object? body, [int status = 200]) => (status: status, body: body);
Reply refuse(int status, String code) => (
  status: status,
  body: {
    'error': {'code': code, 'message': 'x'},
  },
);

class Call {
  Call(this.options);

  final RequestOptions options;

  String get route => '${options.method} ${options.uri.path}';
  String? get token =>
      (options.headers['Authorization'] as String?)?.substring(7);
  Map<String, Object?> get body => options.data as Map<String, Object?>;
  Map<String, String> get query => options.uri.queryParameters;
}

/// Answers by route, such as `GET /v1/orders`. A handler may throw
/// [noInternet] or wait on a completer.
class FakeServer implements HttpClientAdapter {
  final handlers = <String, FutureOr<Reply> Function(Call call)>{};
  final calls = <Call>[];
  bool isOffline = false;

  void on(String route, FutureOr<Reply> Function(Call call) handler) =>
      handlers[route] = handler;

  int count(String route) => calls.where((c) => c.route == route).length;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await requestStream?.drain<void>();
    final call = Call(options);
    calls.add(call);
    if (isOffline) throw noInternet(options);
    final handler = handlers[call.route];
    if (handler == null) throw StateError('No handler for ${call.route}');
    final reply = await handler(call);
    return ResponseBody.fromString(
      reply.body == null ? '' : jsonEncode(reply.body),
      reply.status,
      headers: {
        if (reply.body != null)
          Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

DioException noInternet(RequestOptions options) =>
    DioException.connectionError(requestOptions: options, reason: 'offline');

class MemorySecureStore implements SecureStore {
  final values = <String, String>{};

  /// When set, writes wait for it.
  Completer<void>? holdWrites;
  bool failWrites = false;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    await holdWrites?.future;
    if (failWrites) throw Exception('disk');
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<void> deleteAll() async {
    if (failWrites) throw Exception('disk');
    values.clear();
  }
}

class MemoryLocalStore extends LocalStore {
  final files = <String, Uint8List>{};

  @override
  Future<Uint8List?> read(String name) async => files[name];

  @override
  Future<void> write(
    String name,
    Uint8List bytes, {
    bool onlyIfExists = false,
  }) async {
    if (!onlyIfExists || files.containsKey(name)) files[name] = bytes;
  }

  @override
  Future<void> delete(String name) async => files.remove(name);

  @override
  Future<List<String>> names() async => files.keys.toList();
}

class FakeNetwork implements NetworkStatus {
  final controller = StreamController<bool>.broadcast();

  @override
  Future<bool> isOnline() async => true;

  @override
  Stream<bool> get changes => controller.stream;
}

class FakePicker implements PhotoPicker {
  Uint8List? photo = Uint8List.fromList([1, 2, 3]);
  Uint8List? lost;
  int cleared = 0;

  @override
  Future<void> clearLeftovers() async => cleared++;

  @override
  Future<Uint8List?> pick(PhotoSource source) async => photo;

  @override
  Future<Uint8List?> recoverLost() async => lost;
}

class FakeLocation implements CoarseLocation, PickupLocation {
  LocationProblem? problem;

  /// Keeps the answer back until completed.
  Completer<void>? hold;

  @override
  Future<LatLng> current() async {
    await hold?.future;
    if (problem case final problem?) throw LocationException(problem);
    return (lat: 27.62, lng: 85.54);
  }
}

class FakePush implements PushService {
  String? value = 'push-1';
  final changes = StreamController<String>.broadcast();
  bool isOffline = false;
  int deleted = 0;

  @override
  Future<void> deleteToken() async {
    if (isOffline) throw Exception('offline');
    deleted++;
    value = 'push-${deleted + 1}';
  }

  @override
  Future<String?> token() async => value;

  @override
  Stream<String> get tokenChanges => changes.stream;

  @override
  Stream<String> get openedOrders => const Stream.empty();
}

/// The whole app without a screen, on a fake phone and server.
class TestApp {
  TestApp({MemorySecureStore? secure, MemoryLocalStore? local})
    : secure = secure ?? MemorySecureStore(),
      local = local ?? MemoryLocalStore();

  final MemorySecureStore secure;
  final MemoryLocalStore local;
  final server = FakeServer();
  final network = FakeNetwork();
  final picker = FakePicker();
  final location = FakeLocation();
  PushService push = const NoPushService();

  /// 09:45 in Nepal.
  DateTime now = DateTime.utc(2026, 12, 23, 4);

  late final container = ProviderContainer.test(
    overrides: [
      clockProvider.overrideWithValue(() => now),
      secureStoreProvider.overrideWithValue(secure),
      localStoreProvider.overrideWithValue(local),
      networkStatusProvider.overrideWithValue(network),
      photoPickerProvider.overrideWithValue(picker),
      photoCompressorProvider.overrideWithValue(
        PhotoCompressor((photo, longSide, quality) async => photo),
      ),
      coarseLocationProvider.overrideWithValue(location),
      pickupLocationProvider.overrideWithValue(location),
      pushServiceProvider.overrideWithValue(push),
      apiClientProvider.overrideWith((ref) {
        final client = ApiClient(
          config: testConfig,
          tokens: ref.watch(tokenStoreProvider),
          adapter: server,
        );
        ref.onDispose(client.close);
        return client;
      }),
    ],
  );

  SessionState get session => container.read(sessionProvider);

  /// Starts the app and waits until it knows who is signed in.
  Future<void> start() async {
    container.listen(sessionProvider, (_, _) {});
    await until(() => session is! SessionLoading);
  }

  /// Puts a finished sign in on the phone, then starts.
  Future<void> startSignedIn({String role = 'farmer', String id = 'u1'}) async {
    final profile = profileJson(id: id, role: role);
    secure.values['session'] = jsonEncode({
      'accessToken': 'a1',
      'refreshToken': 'r1',
    });
    secure.values['profile'] = jsonEncode(profile);
    await local.writeJson('device_installed.json', {'installed': true});
    server
      ..on('GET /v1/profile', (_) => ok(profile))
      ..on('POST /v1/auth/logout', (_) => ok(null, 204))
      ..on('POST /v1/events', (_) => ok(null, 204))
      ..on('GET /v1/produce-types', (_) => ok(produceTypesJson));
    await start();
  }
}

final testConfig = ApiConfig('https://api.test');

/// Lets everything already started finish. Many short waits, because on a busy
/// computer one long wait may end before the work gets a turn.
Future<void> settle() async {
  for (var i = 0; i < 15; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 2));
  }
}

Future<void> until(bool Function() condition) async {
  for (var i = 0; i < 200; i++) {
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  _failNow('Condition was not met in time');
}

Never _failNow(String reason) => throw TestFailure(reason);

TokenStore signedInTokens(SecureStore store) =>
    TokenStore(store)..signIn(const Tokens(access: 'a1', refresh: 'r1'));
