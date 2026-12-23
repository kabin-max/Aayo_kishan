import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../auth/state/session_controller.dart';
import '../../listings/data/listing.dart';
import '../../listings/state/listing_detail_controller.dart';
import '../../listings/state/my_listings_controller.dart';
import '../data/order.dart';
import 'orders_controller.dart';

final orderActionsProvider =
    NotifierProvider<OrderActions, Map<String, OrderStatus>>(OrderActions.new);

/// Everything that changes an order.
///
/// The state holds the status each order is expected to get while the server
/// answers. Screens show it on top of the server's data, so undoing a failed
/// action means forgetting the expected status.
class OrderActions extends Notifier<Map<String, OrderStatus>> {
  final _requesting = <String, Future<Order>>{};

  @override
  Map<String, OrderStatus> build() {
    ref.watch(userIdProvider);
    return const {};
  }

  /// Accepts, declines, cancels or completes. Shows the result at once, and
  /// throws [ApiException] after undoing it if the server refuses. A second
  /// tap while the first is on its way does nothing.
  Future<void> run(String orderId, OrderAction action) async {
    if (state.containsKey(orderId)) return;
    state = {...state, orderId: action.to};
    try {
      final order = await ref
          .read(ordersRepositoryProvider)
          .act(orderId, action);
      if (!ref.mounted) return;
      _put(order);
      if (action == OrderAction.accept) ref.invalidate(myListingsProvider);
    } on ApiException {
      // The order may have changed elsewhere, or the answer may have been
      // lost after the server did it.
      if (ref.mounted) unawaited(_reload(orderId));
      rethrow;
    } finally {
      if (ref.mounted) state = {...state}..remove(orderId);
    }
  }

  /// Sends a buy request. The server sets the price. A second tap while the
  /// first is on its way waits for the same answer.
  Future<Order> request(Listing listing, double quantityKg) =>
      _requesting[listing.id] ??= _request(
        listing,
        quantityKg,
      ).whenComplete(() => _requesting.remove(listing.id)?.ignore());

  Future<Order> _request(Listing listing, double quantityKg) async {
    final userId = ref.read(userIdProvider);
    if (userId == null) throw const ApiException(ErrorCode.unauthenticated);
    final order = await ref
        .read(ordersRepositoryProvider)
        .request(userId, listing, quantityKg);
    if (ref.mounted) {
      _put(order);
      ref.invalidate(listingDetailProvider(listing.id));
    }
    return order;
  }

  /// Rates a completed order, from 1 to 5.
  Future<void> review(Order order, int rating, {String comment = ''}) async {
    final text = comment.trim();
    try {
      await ref
          .read(reviewsRepositoryProvider)
          .create(order.id, rating, text.isEmpty ? null : text);
    } on ApiException catch (error) {
      // An earlier try got through, but its answer was lost.
      if (error.code != ErrorCode.alreadyReviewed) rethrow;
    }
    if (ref.mounted) _put(order.copyWith(reviewed: true));
  }

  Future<void> _reload(String orderId) async {
    try {
      final order = await ref.read(ordersRepositoryProvider).get(orderId);
      if (ref.mounted) _put(order);
    } on ApiException {
      return;
    }
  }

  void _put(Order order) {
    if (ref.read(serverOrdersProvider.exists)) {
      ref.read(serverOrdersProvider.notifier).put(order);
    }
    if (ref.read(serverOrderProvider(order.id).exists)) {
      ref.read(serverOrderProvider(order.id).notifier).put(order);
    }
  }
}
