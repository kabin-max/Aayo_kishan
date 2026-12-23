import 'package:flutter/foundation.dart';

import '../../../core/api/json.dart';
import '../../profile/data/profile.dart';

enum OrderStatus {
  requested,
  accepted,
  declined,
  expired,
  completed,
  cancelled,
}

enum OrderAction {
  accept(OrderStatus.requested, OrderStatus.accepted, UserRole.farmer),
  decline(OrderStatus.requested, OrderStatus.declined, UserRole.farmer),
  cancel(OrderStatus.requested, OrderStatus.cancelled, UserRole.consumer),
  complete(OrderStatus.accepted, OrderStatus.completed, UserRole.farmer);

  const OrderAction(this.from, this.to, this.by);

  final OrderStatus from;
  final OrderStatus to;
  final UserRole by;
}

/// The other person in the order.
typedef Counterpart = ({
  String id,
  String name,
  String municipality,
  String district,
});

/// Where the produce is collected, which may differ from the farmer's address.
typedef Pickup = ({String municipality, String district});

/// Present only while the order is accepted. The position is only sent to the
/// buyer.
typedef Contact = ({String phone, double? lat, double? lng});

@immutable
class Order {
  const Order({
    required this.id,
    required this.listingId,
    required this.status,
    required this.produceTypeId,
    required this.nameNe,
    required this.nameEn,
    required this.photoUrl,
    required this.quantityKg,
    required this.pricePerKg,
    required this.subtotal,
    required this.serviceFee,
    required this.total,
    required this.expiresAt,
    required this.createdAt,
    required this.updatedAt,
    required this.counterpart,
    required this.pickup,
    required this.contact,
    required this.reviewed,
  });

  factory Order.fromJson(Json json) {
    final other = json['counterpart']! as Json;
    final pickup = json['pickup']! as Json;
    final contact = json['contact'] as Json?;
    return Order(
      id: json['id']! as String,
      listingId: json['listingId']! as String,
      status: OrderStatus.values.byName(json['status']! as String),
      produceTypeId: json['produceTypeId']! as int,
      nameNe: json['nameNe']! as String,
      nameEn: json['nameEn']! as String,
      photoUrl: json['photoUrl'] as String?,
      quantityKg: asDouble(json['quantityKg']),
      pricePerKg: asDouble(json['pricePerKg']),
      subtotal: asDouble(json['subtotal']),
      serviceFee: asDouble(json['serviceFee']),
      total: asDouble(json['total']),
      expiresAt: asTime(json['expiresAt']),
      createdAt: asTime(json['createdAt']),
      updatedAt: asTime(json['updatedAt']),
      counterpart: (
        id: other['id']! as String,
        name: other['name']! as String,
        municipality: other['municipality']! as String,
        district: other['district']! as String,
      ),
      pickup: (
        municipality: pickup['municipality']! as String,
        district: pickup['district']! as String,
      ),
      contact: contact == null
          ? null
          : (
              phone: contact['phone']! as String,
              lat: asDoubleOrNull(contact['lat']),
              lng: asDoubleOrNull(contact['lng']),
            ),
      reviewed: json['reviewed']! as bool,
    );
  }

  final String id;
  final String listingId;
  final OrderStatus status;
  final int produceTypeId;
  final String nameNe;
  final String nameEn;
  final String? photoUrl;
  final double quantityKg;
  final double pricePerKg;
  final double subtotal;
  final double serviceFee;
  final double total;
  final DateTime expiresAt;
  final DateTime createdAt;
  final DateTime updatedAt;
  final Counterpart counterpart;
  final Pickup pickup;
  final Contact? contact;
  final bool reviewed;

  String name({required bool nepali}) => nepali ? nameNe : nameEn;

  /// An unanswered request counts as expired as soon as its time is up.
  OrderStatus statusAt(DateTime now) =>
      status == OrderStatus.requested && !now.isBefore(expiresAt)
      ? OrderStatus.expired
      : status;

  Set<OrderAction> actionsFor(UserRole role, DateTime now) => {
    for (final action in OrderAction.values)
      if (action.by == role && action.from == statusAt(now)) action,
  };

  bool canReview(UserRole role) =>
      role == UserRole.consumer && status == OrderStatus.completed && !reviewed;

  Order copyWith({OrderStatus? status, bool? reviewed}) => Order(
    id: id,
    listingId: listingId,
    status: status ?? this.status,
    produceTypeId: produceTypeId,
    nameNe: nameNe,
    nameEn: nameEn,
    photoUrl: photoUrl,
    quantityKg: quantityKg,
    pricePerKg: pricePerKg,
    subtotal: subtotal,
    serviceFee: serviceFee,
    total: total,
    expiresAt: expiresAt,
    createdAt: createdAt,
    updatedAt: updatedAt,
    counterpart: counterpart,
    pickup: pickup,
    // The server hides it again as soon as the order is no longer accepted.
    contact: (status ?? this.status) == OrderStatus.accepted ? contact : null,
    reviewed: reviewed ?? this.reviewed,
  );
}
