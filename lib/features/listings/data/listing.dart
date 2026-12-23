import 'package:flutter/foundation.dart';

import '../../../core/api/json.dart';
import '../../../core/format/nepal_time.dart';
import 'produce_type.dart';

enum ListingStatus {
  active('active'),
  soldOut('sold_out'),

  /// By the farmer.
  closed('closed'),

  /// By the Kisan team.
  hidden('hidden');

  const ListingStatus(this.wire);

  final String wire;

  static ListingStatus fromWire(Object? wire) =>
      values.firstWhere((s) => s.wire == wire);
}

/// Quantity times price in rupees, calculated in whole paisa and rounded half
/// up like the database. Both inputs have at most two decimals, so turning
/// them into whole hundredths is exact.
double orderTotal(double quantityKg, double pricePerKg) {
  final product = (quantityKg * 100).round() * (pricePerKg * 100).round();
  return ((product + 50) ~/ 100) / 100;
}

/// A listing in the public feed.
@immutable
class Listing {
  const Listing({
    required this.id,
    required this.produceTypeId,
    required this.nameNe,
    required this.nameEn,
    required this.category,
    required this.photoUrl,
    required this.quantityRemainingKg,
    required this.pricePerKg,
    required this.district,
    required this.municipality,
    required this.distanceKm,
    required this.availableUntil,
    required this.status,
    required this.farmerId,
    required this.farmerName,
    required this.farmerRating,
    required this.farmerReviewCount,
    required this.createdAt,
  });

  factory Listing.fromJson(Json json) => Listing(
    id: json['id']! as String,
    produceTypeId: json['produceTypeId']! as int,
    nameNe: json['nameNe']! as String,
    nameEn: json['nameEn']! as String,
    category: ProduceCategory.values.byName(json['category']! as String),
    photoUrl: json['photoUrl'] as String?,
    quantityRemainingKg: asDouble(json['quantityRemainingKg']),
    pricePerKg: asDouble(json['pricePerKg']),
    district: json['district']! as String,
    municipality: json['municipality']! as String,
    distanceKm: asDoubleOrNull(json['distanceKm']),
    availableUntil: asDate(json['availableUntil']),
    status: ListingStatus.fromWire(json['status']),
    farmerId: json['farmerId']! as String,
    farmerName: json['farmerName']! as String,
    farmerRating: asDoubleOrNull(json['farmerRating']),
    farmerReviewCount: json['farmerReviewCount']! as int,
    createdAt: asTime(json['createdAt']),
  );

  final String id;
  final int produceTypeId;
  final String nameNe;
  final String nameEn;
  final ProduceCategory category;
  final String? photoUrl;
  final double quantityRemainingKg;
  final double pricePerKg;
  final String district;
  final String municipality;
  final double? distanceKm;
  final DateTime availableUntil;
  final ListingStatus status;
  final String farmerId;
  final String farmerName;
  final double? farmerRating;
  final int farmerReviewCount;
  final DateTime createdAt;

  /// Whether it can still be bought. The server also returns listings whose
  /// last day has passed.
  bool isAvailable(DateTime now) =>
      status == ListingStatus.active &&
      quantityRemainingKg > 0 &&
      !availableUntil.isBefore(nepalToday(now));

  String name({required bool nepali}) => nepali ? nameNe : nameEn;

  Json toJson() => {
    'id': id,
    'produceTypeId': produceTypeId,
    'nameNe': nameNe,
    'nameEn': nameEn,
    'category': category.name,
    'photoUrl': photoUrl,
    'quantityRemainingKg': quantityRemainingKg,
    'pricePerKg': pricePerKg,
    'district': district,
    'municipality': municipality,
    'distanceKm': distanceKm,
    'availableUntil': dateToJson(availableUntil),
    'status': status.wire,
    'farmerId': farmerId,
    'farmerName': farmerName,
    'farmerRating': farmerRating,
    'farmerReviewCount': farmerReviewCount,
    'createdAt': createdAt.toIso8601String(),
  };
}

/// One of the signed-in farmer's own listings.
@immutable
class MyListing {
  const MyListing({
    required this.id,
    required this.produceTypeId,
    required this.nameNe,
    required this.nameEn,
    required this.photoUrl,
    required this.quantityKg,
    required this.quantityRemainingKg,
    required this.pricePerKg,
    required this.availableUntil,
    required this.status,
    required this.pendingRequests,
    required this.createdAt,
  });

  factory MyListing.fromJson(Json json) => MyListing(
    id: json['id']! as String,
    produceTypeId: json['produceTypeId']! as int,
    nameNe: json['nameNe']! as String,
    nameEn: json['nameEn']! as String,
    photoUrl: json['photoUrl'] as String?,
    quantityKg: asDouble(json['quantityKg']),
    quantityRemainingKg: asDouble(json['quantityRemainingKg']),
    pricePerKg: asDouble(json['pricePerKg']),
    availableUntil: asDate(json['availableUntil']),
    status: ListingStatus.fromWire(json['status']),
    pendingRequests: json['pendingRequests']! as int,
    createdAt: asTime(json['createdAt']),
  );

  final String id;
  final int produceTypeId;
  final String nameNe;
  final String nameEn;
  final String? photoUrl;
  final double quantityKg;
  final double quantityRemainingKg;
  final double pricePerKg;
  final DateTime availableUntil;
  final ListingStatus status;
  final int pendingRequests;
  final DateTime createdAt;

  /// Whether buyers can no longer see it because its last day has passed.
  bool isPast(DateTime now) => availableUntil.isBefore(nepalToday(now));

  String name({required bool nepali}) => nepali ? nameNe : nameEn;
}
