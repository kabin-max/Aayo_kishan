Map<String, Object?> profileJson({String id = 'u1', String role = 'farmer'}) =>
    {
      'id': id,
      'role': role,
      'fullName': 'Maya Tamang',
      'phone': '+9779800000001',
      'district': 'Kavre',
      'municipality': 'Panauti',
      'language': 'ne',
    };

Map<String, Object?> sessionJson({
  String access = 'a1',
  String refresh = 'r1',
  Object? profile,
}) => {
  'accessToken': access,
  'refreshToken': refresh,
  'expiresIn': 900,
  'profile': profile,
};

Map<String, Object?> page(List<Object?> items, [String? next]) => {
  'items': items,
  'nextCursor': next,
};

const produceTypesJson = {
  'items': [
    {
      'id': 1,
      'nameNe': 'गोलभेँडा',
      'nameEn': 'Tomato',
      'category': 'fruiting',
      'iconUrl': null,
    },
    {
      'id': 2,
      'nameNe': 'आलु',
      'nameEn': 'Potato',
      'category': 'root',
      'iconUrl': '/icons/potato.png',
    },
  ],
};

Map<String, Object?> listingJson(
  String id, {
  String nameEn = 'Tomato',
  String category = 'fruiting',
  String availableUntil = '2026-12-30',
}) => {
  'id': id,
  'produceTypeId': 1,
  'nameNe': 'गोलभेँडा',
  'nameEn': nameEn,
  'category': category,
  'photoUrl': 'https://api.test/photos/$id.jpg',
  'quantityRemainingKg': 40,
  'pricePerKg': 80.5,
  'district': 'Kavre',
  'municipality': 'Panauti',
  'distanceKm': null,
  'availableUntil': availableUntil,
  'status': 'active',
  'farmerId': 'f1',
  'farmerName': 'Maya Tamang',
  'farmerRating': 4.5,
  'farmerReviewCount': 2,
  'createdAt': '2026-12-23T03:00:00.000Z',
};

Map<String, Object?> myListingJson(String id) => {
  'id': id,
  'produceTypeId': 1,
  'nameNe': 'गोलभेँडा',
  'nameEn': 'Tomato',
  'photoUrl': null,
  'quantityKg': 50,
  'quantityRemainingKg': 40,
  'pricePerKg': 80,
  'availableUntil': '2026-12-30',
  'status': 'sold_out',
  'pendingRequests': 3,
  'createdAt': '2026-12-23T03:00:00.000Z',
};

Map<String, Object?> orderJson(
  String id, {
  String status = 'requested',
  int version = 0,
  bool withContact = false,
}) => {
  'id': id,
  'listingId': 'l1',
  'status': status,
  'produceTypeId': 1,
  'nameNe': 'गोलभेँडा',
  'nameEn': 'Tomato',
  'photoUrl': null,
  'quantityKg': 10,
  'pricePerKg': 80,
  'subtotal': 800,
  'serviceFee': 0,
  'total': 800,
  'expiresAt': '2026-12-24T03:00:00.000Z',
  'createdAt': '2026-12-23T03:00:00.000Z',
  'updatedAt': '2026-12-23T03:0$version:00.000Z',
  'counterpart': {
    'id': 'c1',
    'name': 'Nabin Rai',
    'municipality': 'Lalitpur',
    'district': 'Lalitpur',
  },
  'pickup': {'municipality': 'Panauti', 'district': 'Kavre'},
  'contact': withContact
      ? {'phone': '+9779811111111', 'lat': null, 'lng': null}
      : null,
  'reviewed': false,
};
