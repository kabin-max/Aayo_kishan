import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../core/api/token_store.dart';
import '../../../core/storage/secure_store.dart';
import '../../profile/data/profile.dart';

/// A code on its way by SMS. Codes only work with the challenge they were
/// sent for.
typedef CodeChallenge = ({String id, String phone});

class AuthRepository {
  AuthRepository(this._api, this._tokens, this._store);

  static const _deviceKey = 'device_id';
  static const _profileKey = 'profile';
  static const _trustSecretKey = 'trust_secret';

  final ApiClient _api;
  final TokenStore _tokens;
  final SecureStore _store;
  Future<String>? _deviceId;

  Future<CodeChallenge> sendCode(String phone) async {
    final trusted = await _deviceToken(phone);
    return _api.send(
      'POST',
      'v1/auth/otp',
      body: {
        'phone': phone,
        'deviceId': await _device(),
        'deviceToken': ?trusted,
      },
      signedIn: false,
      decode: (json) => (id: json['challengeId']! as String, phone: phone),
    );
  }

  /// Signs in. Returns null when the account has no profile yet.
  Future<Profile?> verify(CodeChallenge challenge, String code) async {
    final (tokens, trusted, profile) = await _api.send(
      'POST',
      'v1/auth/verify',
      body: {
        'challengeId': challenge.id,
        'code': code,
        'deviceId': await _device(),
      },
      signedIn: false,
      decode: (json) {
        final profile = json['profile'];
        return (
          Tokens.fromJson(json),
          json['deviceToken'] as String?,
          profile == null ? null : Profile.fromJson(profile as Json),
        );
      },
    );
    if (trusted != null) {
      try {
        await _store.write(await _trustKey(challenge.phone), trusted);
      } on Exception {
        // The next sign in then counts as a new phone.
      }
    }
    await _tokens.signIn(tokens);
    return profile;
  }

  Future<void> signOutEverywhere() => _api.run('POST', 'v1/auth/logout-all');

  /// The profile kept for starting without internet. It holds the user's phone
  /// number, so it stays in secure storage.
  Future<Profile?> savedProfile() async {
    try {
      final saved = await _store.read(_profileKey);
      return saved == null ? null : Profile.fromJson(jsonDecode(saved) as Json);
    } on Object {
      return null;
    }
  }

  Future<void> saveProfile(Profile? profile) async {
    try {
      await (profile == null
          ? _store.delete(_profileKey)
          : _store.write(_profileKey, jsonEncode(profile.toJson())));
    } on Exception {
      // Only a convenience: the next start asks the server.
    }
  }

  /// Proof that this phone signed in to [phone] before. It gives the phone its
  /// own limit for codes, so a stranger asking for codes cannot lock it out.
  /// Signing out keeps it, because that is when it is needed. It cannot open
  /// the account.
  Future<String?> _deviceToken(String phone) async {
    try {
      return await _store.read(await _trustKey(phone));
    } on Exception {
      return null;
    }
  }

  /// Hides the phone number, because Android does not encrypt key names. The
  /// secret keeps anyone from finding it by hashing every possible number.
  Future<String> _trustKey(String phone) async {
    var secret = await _store.read(_trustSecretKey);
    if (secret == null) {
      final random = Random.secure();
      secret = base64Encode([for (var i = 0; i < 32; i++) random.nextInt(256)]);
      await _store.write(_trustSecretKey, secret);
    }
    final hash = Hmac(sha256, base64Decode(secret)).convert(utf8.encode(phone));
    return 'device_token_$hash';
  }

  /// A random id for this install, used only to limit codes per phone.
  Future<String> _device() => _deviceId ??= _loadDevice();

  Future<String> _loadDevice() async {
    String? id;
    try {
      id = await _store.read(_deviceKey);
      if (id == null) await _store.write(_deviceKey, id = const Uuid().v4());
    } on Exception {
      id ??= const Uuid().v4();
    }
    return id;
  }
}
