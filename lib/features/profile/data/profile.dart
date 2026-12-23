import 'package:flutter/foundation.dart';

import '../../../core/api/json.dart';

enum UserRole { farmer, consumer, admin }

@immutable
class Profile {
  const Profile({
    required this.id,
    required this.role,
    required this.fullName,
    required this.phone,
    required this.district,
    required this.municipality,
    required this.language,
  });

  factory Profile.fromJson(Json json) => Profile(
    id: json['id']! as String,
    role: UserRole.values.byName(json['role']! as String),
    fullName: json['fullName']! as String,
    phone: json['phone']! as String,
    district: json['district']! as String,
    municipality: json['municipality']! as String,
    language: json['language']! as String,
  );

  final String id;
  final UserRole role;
  final String fullName;
  final String phone;
  final String district;
  final String municipality;

  /// `ne` or `en`.
  final String language;

  Json toJson() => {
    'id': id,
    'role': role.name,
    'fullName': fullName,
    'phone': phone,
    'district': district,
    'municipality': municipality,
    'language': language,
  };
}
