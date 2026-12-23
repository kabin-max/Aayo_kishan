import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

import 'api_config.dart';
import 'api_exception.dart';
import 'json.dart';
import 'token_store.dart';

/// Every call to the Kisan API. Throws only [ApiException].
///
/// Nothing here logs requests, because they carry phone numbers and tokens.
class ApiClient {
  ApiClient({
    required ApiConfig config,
    required this._tokens,
    HttpClientAdapter? adapter,
  }) : _dio = Dio(
         BaseOptions(
           baseUrl: config.base.toString(),
           connectTimeout: const Duration(seconds: 10),
           sendTimeout: const Duration(seconds: 60),
           receiveTimeout: const Duration(seconds: 20),
           followRedirects: false,
           validateStatus: (_) => true,
         ),
       ) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
  }

  final Dio _dio;
  final TokenStore _tokens;
  final _sessionExpired = StreamController<void>.broadcast();
  ({int generation, Future<void> done})? _refresh;

  /// Fires when the server no longer accepts this sign in.
  Stream<void> get onSessionExpired => _sessionExpired.stream;

  void close() {
    _dio.close(force: true);
    unawaited(_sessionExpired.close());
  }

  /// Sends a request and decodes its JSON object.
  Future<T> send<T>(
    String method,
    String path, {
    required T Function(Json json) decode,
    Json? query,
    Json? body,
    bool signedIn = true,
  }) async {
    final data = await _send(method, path, query, () => body, signedIn);
    return _decode(data, decode);
  }

  /// Sends a request whose answer has no body.
  Future<void> run(
    String method,
    String path, {
    Json? body,
    bool signedIn = true,
  }) => _send(method, path, null, () => body, signedIn);

  /// Like [send], but with [accessToken] instead of the signed-in user's.
  /// Never refreshes, and never ends the user's session.
  Future<T> sendAs<T>(
    String? accessToken,
    String method,
    String path, {
    required T Function(Json json) decode,
    Json? body,
  }) async =>
      _decode(await _sendOnce(method, path, null, body, accessToken), decode);

  /// Like [run], but with [accessToken] instead of the signed-in user's.
  Future<void> runAs(String accessToken, String method, String path) =>
      _sendOnce(method, path, null, null, accessToken);

  Future<T> uploadPhoto<T>(
    String path,
    Uint8List bytes, {
    required T Function(Json json) decode,
  }) async {
    // Built for each attempt, because a form can only be sent once.
    FormData form() => FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: 'photo.jpg',
        contentType: DioMediaType('image', 'jpeg'),
      ),
    });
    return _decode(await _send('POST', path, null, form, true), decode);
  }

  T _decode<T>(Object? data, T Function(Json json) decode) {
    try {
      return decode(data! as Json);
    } on TypeError {
      throw const ApiException(ErrorCode.unknown);
    } on FormatException {
      throw const ApiException(ErrorCode.unknown);
    } on ArgumentError {
      throw const ApiException(ErrorCode.unknown);
    }
  }

  Future<Object?> _send(
    String method,
    String path,
    Json? query,
    Object? Function() body,
    bool signedIn,
  ) async {
    if (!signedIn) return _sendOnce(method, path, query, body());

    final generation = _tokens.generation;
    final used = _tokens.current;
    if (used == null) throw const ApiException(ErrorCode.unauthenticated);
    try {
      Object? data;
      try {
        data = await _sendOnce(method, path, query, body(), used.access);
      } on ApiException catch (error) {
        if (error.code != ErrorCode.unauthenticated) rethrow;
        _checkSameUser(generation);
        // Another request may already have fetched new tokens.
        if (_tokens.current!.access == used.access) {
          await _refreshTokens(generation);
          _checkSameUser(generation);
        }
        final access = _tokens.current!.access;
        data = await _sendOnce(method, path, query, body(), access);
      }
      _checkSameUser(generation);
      return data;
    } on ApiException {
      _checkSameUser(generation);
      rethrow;
    }
  }

  /// Drops answers that arrive after the user signed out or changed.
  void _checkSameUser(int generation) {
    if (_tokens.generation != generation) {
      throw const ApiException(ErrorCode.unauthenticated);
    }
  }

  /// One refresh serves every waiting request. A second one with the same
  /// token would make the first one's answer worthless.
  Future<void> _refreshTokens(int generation) {
    final running = _refresh;
    if (running != null && running.generation == generation) {
      return running.done;
    }
    late final ({int generation, Future<void> done}) mine;
    final done = _fetchTokens(generation).whenComplete(() {
      if (identical(_refresh, mine)) _refresh = null;
    });
    mine = (generation: generation, done: done);
    _refresh = mine;
    return done;
  }

  Future<void> _fetchTokens(int generation) async {
    try {
      final data = await _sendOnce('POST', 'v1/auth/refresh', null, {
        'refreshToken': _tokens.current!.refresh,
      });
      await _tokens.rotate(generation, _decode(data, Tokens.fromJson));
    } on ApiException catch (error) {
      // Only this answer ends the session. After any other problem the old
      // token is kept: the server takes it again when its answer was lost.
      if (error.code != ErrorCode.invalidRefreshToken) {
        throw error.code == ErrorCode.unauthenticated
            ? ApiException(ErrorCode.unknown, status: error.status)
            : error;
      }
      if (_tokens.generation == generation) {
        await _tokens.clear();
        if (!_sessionExpired.isClosed) _sessionExpired.add(null);
      }
      throw const ApiException(ErrorCode.unauthenticated, status: 401);
    }
  }

  Future<Object?> _sendOnce(
    String method,
    String path,
    Json? query,
    Object? body, [
    String? accessToken,
  ]) async {
    final Response<Object?> response;
    try {
      response = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query == null
            ? null
            : {for (final MapEntry(:key, :value) in query.entries) key: ?value},
        options: Options(
          method: method,
          headers: accessToken == null
              ? null
              : {'Authorization': 'Bearer $accessToken'},
        ),
      );
    } on DioException catch (error) {
      throw ApiException(_transportCode(error));
    }
    final status = response.statusCode ?? 0;
    if (status >= 200 && status < 300) return response.data;
    final data = response.data;
    final error = data is Json ? data['error'] : null;
    var code = ErrorCode.fromWire(error is Json ? error['code'] : null);
    if (code == ErrorCode.unknown && status == 401) {
      code = ErrorCode.unauthenticated;
    }
    throw ApiException(code, status: status);
  }

  ErrorCode _transportCode(DioException error) => switch (error.type) {
    DioExceptionType.connectionTimeout ||
    DioExceptionType.sendTimeout ||
    DioExceptionType.receiveTimeout => ErrorCode.timeout,
    DioExceptionType.connectionError => ErrorCode.offline,
    _ when error.error is SocketException || error.error is HttpException =>
      ErrorCode.offline,
    _ => ErrorCode.unknown,
  };
}
