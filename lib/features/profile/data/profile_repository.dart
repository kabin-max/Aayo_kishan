import '../../../core/api/api_client.dart';
import '../../../core/limits.dart';
import 'profile.dart';

class ProfileRepository {
  const ProfileRepository(this._api);

  final ApiClient _api;

  Future<Profile> get() =>
      _api.send('GET', 'v1/profile', decode: Profile.fromJson);

  Future<Profile> create({
    required UserRole role,
    required String fullName,
    required String district,
    required String municipality,
    required String language,
  }) async {
    Limits.check([fullName, district, municipality].every(Limits.isName));
    return _api.send(
      'POST',
      'v1/profile',
      body: {
        'role': role.name,
        'fullName': fullName,
        'district': district,
        'municipality': municipality,
        'language': language,
      },
      decode: Profile.fromJson,
    );
  }

  /// Sends only the fields given.
  Future<Profile> update({
    String? fullName,
    String? district,
    String? municipality,
    String? language,
  }) async {
    Limits.check(
      [fullName, district, municipality].nonNulls.every(Limits.isName),
    );
    return _api.send(
      'PATCH',
      'v1/profile',
      body: {
        'fullName': ?fullName,
        'district': ?district,
        'municipality': ?municipality,
        'language': ?language,
      },
      decode: Profile.fromJson,
    );
  }
}
