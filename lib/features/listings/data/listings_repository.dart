import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/json.dart';
import '../../../core/device/coarse_location.dart';
import 'listing.dart';
import 'produce_type.dart';

@immutable
class BrowseFilters {
  const BrowseFilters({
    this.query = '',
    this.category,
    this.near,
    this.radiusKm,
  });

  final String query;
  final ProduceCategory? category;
  final LatLng? near;
  final int? radiusKm;

  /// Whether this is the plain feed, the one kept for offline use.
  bool get isPlain => query.isEmpty && category == null;

  /// Applies the filters to saved listings while there is no internet.
  bool matches(Listing listing) {
    final distance = listing.distanceKm;
    return matchesName(query, listing.nameNe, listing.nameEn) &&
        (category == null || listing.category == category) &&
        (radiusKm == null || distance == null || distance <= radiusKm!);
  }

  @override
  bool operator ==(Object other) =>
      other is BrowseFilters &&
      other.query == query &&
      other.category == category &&
      other.near == near &&
      other.radiusKm == radiusKm;

  @override
  int get hashCode => Object.hash(query, category, near, radiusKm);
}

/// What a farmer fills in to post. [id] is made by the app, so sending the
/// same listing twice creates it once.
@immutable
class NewListing {
  const NewListing({
    required this.id,
    required this.produceTypeId,
    required this.quantityKg,
    required this.pricePerKg,
    required this.district,
    required this.municipality,
    required this.location,
    required this.availableUntil,
  });

  factory NewListing.fromJson(Json json) => NewListing(
    id: json['id']! as String,
    produceTypeId: json['produceTypeId']! as int,
    quantityKg: asDouble(json['quantityKg']),
    pricePerKg: asDouble(json['pricePerKg']),
    district: json['district']! as String,
    municipality: json['municipality']! as String,
    location: json['lat'] == null
        ? null
        : (lat: asDouble(json['lat']), lng: asDouble(json['lng'])),
    availableUntil: asDate(json['availableUntil']),
  );

  final String id;
  final int produceTypeId;
  final double quantityKg;
  final double pricePerKg;
  final String district;
  final String municipality;
  final LatLng? location;
  final DateTime availableUntil;

  Json toJson() => {
    'id': id,
    'produceTypeId': produceTypeId,
    'quantityKg': quantityKg,
    'pricePerKg': pricePerKg,
    'district': district,
    'municipality': municipality,
    // The API takes both or neither.
    if (location case final location?) ...{
      'lat': location.lat,
      'lng': location.lng,
    },
    'availableUntil': dateToJson(availableUntil),
  };
}

class ListingsRepository {
  const ListingsRepository(this._api);

  final ApiClient _api;

  Future<List<ProduceType>> produceTypes() async {
    final page = await _api.send(
      'GET',
      'v1/produce-types',
      decode: (json) => Page.fromJson(json, ProduceType.fromJson),
    );
    return page.items;
  }

  Future<Page<Listing>> browse(BrowseFilters filters, {String? cursor}) =>
      _api.send(
        'GET',
        'v1/listings',
        query: {
          'q': filters.query.isEmpty ? null : filters.query,
          'category': filters.category?.name,
          'lat': filters.near?.lat,
          'lng': filters.near?.lng,
          'radiusKm': filters.near == null ? null : filters.radiusKm,
          'cursor': cursor,
        },
        decode: (json) => Page.fromJson(json, Listing.fromJson),
      );

  Future<Page<MyListing>> mine({String? cursor}) => _api.send(
    'GET',
    'v1/listings/mine',
    query: {'cursor': cursor},
    decode: (json) => Page.fromJson(json, MyListing.fromJson),
  );

  Future<Listing> get(String id) =>
      _api.send('GET', 'v1/listings/$id', decode: Listing.fromJson);

  Future<void> create(NewListing listing, {required String photoKey}) =>
      _api.run(
        'POST',
        'v1/listings',
        body: {...listing.toJson(), 'photoKey': photoKey},
      );

  Future<void> close(String id) => _api.run('POST', 'v1/listings/$id/close');
}

class PhotosRepository {
  const PhotosRepository(this._api);

  final ApiClient _api;

  /// Uploads a compressed photo and returns the key to post it with.
  Future<String> upload(Uint8List photo) => _api.uploadPhoto(
    'v1/photos',
    photo,
    decode: (json) => json['photoKey']! as String,
  );
}
