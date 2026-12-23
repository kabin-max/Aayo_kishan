import 'dart:async';
import 'dart:convert';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/api/token_store.dart';
import '../../../core/storage/secure_store.dart';

/// Ends sessions on the server after the phone has already signed out.
///
/// Keeps only refresh tokens, in secure storage, until the server confirms.
/// Uses them apart from the signed-in user's tokens, so whoever signs in next
/// is not affected.
class EndingSessions {
  EndingSessions(this._api, this._store);

  static const _key = 'ending_sessions';

  final ApiClient _api;
  final SecureStore _store;
  final _waiting = <String>[];
  Future<void>? _loaded;
  Future<void>? _running;
  bool _runAgain = false;
  Future<void> _lastWrite = Future.value();

  /// Remembers a session to end. Never throws.
  Future<void> add(Tokens tokens) async {
    _access[tokens.refresh] = tokens.access;
    await _load();
    _waiting.add(tokens.refresh);
    await _save();
  }

  /// Access tokens still in memory, which save a refresh right after signing
  /// out.
  final _access = <String, String>{};

  /// Tries to end every waiting session. Never throws.
  Future<void> run() {
    // A run that has started may not have seen the newest session.
    _runAgain = true;
    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    await _load();
    while (_runAgain) {
      _runAgain = false;
      for (final refresh in [..._waiting]) {
        try {
          await _end(refresh);
        } on ApiException {
          continue; // Kept for the next try.
        }
      }
    }
  }

  Future<void> _end(String refresh) async {
    final known = _access.remove(refresh);
    if (known != null) {
      try {
        await _signOut(known);
        await _replace(refresh, null);
        return;
      } on ApiException catch (error) {
        if (error.code != ErrorCode.unauthenticated) rethrow;
        // Too old: get a new one below.
      }
    }
    final Tokens tokens;
    try {
      tokens = await _api.sendAs(
        null,
        'POST',
        'v1/auth/refresh',
        body: {'refreshToken': refresh},
        decode: Tokens.fromJson,
      );
    } on ApiException catch (error) {
      if (error.code != ErrorCode.invalidRefreshToken) rethrow;
      await _replace(refresh, null); // Already over.
      return;
    }
    // Before using it, because that makes the old token worthless.
    await _replace(refresh, tokens.refresh);
    await _signOut(tokens.access);
    await _replace(tokens.refresh, null);
  }

  Future<void> _signOut(String access) =>
      _api.runAs(access, 'POST', 'v1/auth/logout');

  Future<void> _replace(String old, String? replacement) {
    final index = _waiting.indexOf(old);
    if (index >= 0) {
      _waiting.replaceRange(index, index + 1, [?replacement]);
    }
    return _save();
  }

  Future<void> _load() => _loaded ??= Future(() async {
    try {
      final saved = await _store.read(_key);
      if (saved != null) {
        _waiting.addAll((jsonDecode(saved) as List).cast<String>());
      }
    } on Object {
      return; // Unreadable: these sessions end by themselves.
    }
  });

  Future<void> _save() => _lastWrite = _lastWrite.then((_) async {
    try {
      await (_waiting.isEmpty
          ? _store.delete(_key)
          : _store.write(_key, jsonEncode(_waiting)));
    } on Exception {
      return; // Still tried while the app is open.
    }
  });
}
