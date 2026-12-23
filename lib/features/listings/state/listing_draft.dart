import 'package:flutter/foundation.dart';

import '../../../core/api/json.dart';
import '../../../core/device/coarse_location.dart';
import '../../../core/format/nepal_time.dart';
import '../../../core/limits.dart';
import '../data/listings_repository.dart';

/// What is still wrong with a draft, in the order the screen asks for it.
enum DraftProblem {
  photo,
  produce,
  quantity,
  quantityTooHigh,
  price,
  priceTooHigh,
  date,
  dateTooFar,
  place,
  placeTooLong,
}

@immutable
class ListingDraft {
  const ListingDraft({
    required this.id,
    required this.availableUntil,
    this.photo,
    this.produceTypeId,
    this.quantityKg,
    this.pricePerKg,
    this.district = '',
    this.municipality = '',
    this.location,
    this.locatesItself = true,
  });

  factory ListingDraft.fromJson(Json json, Uint8List? photo) => ListingDraft(
    id: json['id']! as String,
    availableUntil: asDate(json['availableUntil']),
    photo: photo,
    produceTypeId: json['produceTypeId'] as int?,
    quantityKg: asDoubleOrNull(json['quantityKg']),
    pricePerKg: asDoubleOrNull(json['pricePerKg']),
    district: json['district']! as String,
    municipality: json['municipality']! as String,
    location: json['lat'] == null
        ? null
        : (lat: asDouble(json['lat']), lng: asDouble(json['lng'])),
    locatesItself: json['locatesItself'] as bool? ?? true,
  );

  /// Becomes the listing's id, so posting twice creates one listing.
  final String id;
  final DateTime availableUntil;

  /// Already compressed.
  final Uint8List? photo;
  final int? produceTypeId;
  final double? quantityKg;
  final double? pricePerKg;
  final String district;
  final String municipality;
  final LatLng? location;

  /// Whether the form may mark the pickup point without being asked. False
  /// once the farmer has removed it.
  final bool locatesItself;

  Json toJson() => {
    'id': id,
    'availableUntil': dateToJson(availableUntil),
    'produceTypeId': produceTypeId,
    'quantityKg': quantityKg,
    'pricePerKg': pricePerKg,
    'district': district,
    'municipality': municipality,
    'lat': location?.lat,
    'lng': location?.lng,
    'locatesItself': locatesItself,
  };

  ListingDraft copyWith({
    Uint8List? photo,
    int? produceTypeId,
    double? quantityKg,
    double? pricePerKg,
    DateTime? availableUntil,
    String? district,
    String? municipality,
    LatLng? location,
  }) => ListingDraft(
    id: id,
    availableUntil: availableUntil ?? this.availableUntil,
    photo: photo ?? this.photo,
    produceTypeId: produceTypeId ?? this.produceTypeId,
    quantityKg: quantityKg ?? this.quantityKg,
    pricePerKg: pricePerKg ?? this.pricePerKg,
    district: district ?? this.district,
    municipality: municipality ?? this.municipality,
    location: location ?? this.location,
    locatesItself: locatesItself,
  );

  ListingDraft withoutLocation() => ListingDraft(
    id: id,
    availableUntil: availableUntil,
    photo: photo,
    produceTypeId: produceTypeId,
    quantityKg: quantityKg,
    pricePerKg: pricePerKg,
    district: district,
    municipality: municipality,
    locatesItself: false,
  );

  /// The latest day a listing may run to, for the date picker.
  static DateTime lastDay(DateTime now) {
    final today = nepalToday(now);
    return DateTime(today.year, today.month, today.day + Limits.maxDaysAhead);
  }

  Set<DraftProblem> problems(DateTime now) => {
    if (photo == null) DraftProblem.photo,
    if (produceTypeId == null) DraftProblem.produce,
    if ((quantityKg ?? 0) < 0.01) DraftProblem.quantity,
    if ((quantityKg ?? 0) > Limits.maxAmount) DraftProblem.quantityTooHigh,
    if ((pricePerKg ?? 0) < 0.01) DraftProblem.price,
    if ((pricePerKg ?? 0) > Limits.maxAmount) DraftProblem.priceTooHigh,
    if (availableUntil.isBefore(nepalToday(now))) DraftProblem.date,
    if (availableUntil.isAfter(lastDay(now))) DraftProblem.dateTooFar,
    if (district.trim().isEmpty || municipality.trim().isEmpty)
      DraftProblem.place
    else if (!Limits.isName(district) || !Limits.isName(municipality))
      DraftProblem.placeTooLong,
  };

  /// Only for a draft without [problems].
  NewListing toListing() => NewListing(
    id: id,
    produceTypeId: produceTypeId!,
    quantityKg: _twoDecimals(quantityKg!),
    pricePerKg: _twoDecimals(pricePerKg!),
    district: district.trim(),
    municipality: municipality.trim(),
    location: location,
    availableUntil: availableUntil,
  );

  static double _twoDecimals(double value) => (value * 100).round() / 100;
}
