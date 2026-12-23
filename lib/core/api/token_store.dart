import 'dart:convert';

import '../storage/secure_store.dart';
import 'json.dart';

class Tokens {
  const Tokens({required this.access, required this.refresh});

  factory Tokens.fromJson(Json json) => Tokens(
    access: json['accessToken']! as String,
    refresh: json['refreshToken']! as String,
  );

  final String access;
  final String refresh;

  Json toJson() => {'accessToken': access, 'refreshToken': refresh};
}

/// Holds the signed-in tokens in memory and in secure storage only.
class TokenStore {
  TokenStore(this._store);

  static const _key = 'session';

  final SecureStore _store;
  Tokens? _current;
  int _generation = 0;
  Future<void> _lastWrite = Future.value();

  Tokens? get current => _current;

  /// Changes at each sign in and sign out, but not when tokens are refreshed.
  /// A request started under an older number must not finish.
  int get generation => _generation;

  Future<void> load() async {
    try {
      final saved = await _store.read(_key);
      if (saved == null) return;
      _current = Tokens.fromJson(jsonDecode(saved) as Json);
    } on Object {
      // Unreadable, for example after a restore to another phone.
      await clear();
    }
  }

  Future<void> signIn(Tokens tokens) {
    _generation++;
    return _save(tokens);
  }

  /// Takes in refreshed tokens, unless the user signed out meanwhile.
  ///
  /// They are on disk before any request uses them. Once the new tokens have
  /// been used, sending the old one again, for example after a restart, would
  /// make the server end the session.
  Future<void> rotate(int generation, Tokens tokens) async {
    if (generation != _generation) return;
    await _write(tokens);
    if (generation == _generation) _current = tokens;
  }

  Future<void> clear() {
    _generation++;
    return _save(null);
  }

  Future<void> _save(Tokens? tokens) {
    _current = tokens;
    return _write(tokens);
  }

  /// Writes in call order, so a slow write cannot bring back older tokens.
  Future<void> _write(Tokens? tokens) =>
      _lastWrite = _lastWrite.then((_) async {
        try {
          if (tokens != null) {
            await _store.write(_key, jsonEncode(tokens.toJson()));
            return;
          }
        } on Exception {
          // Fall through: outdated tokens on disk are worse than none.
        }
        try {
          await _store.delete(_key);
        } on Exception {
          return;
        }
      });
}
