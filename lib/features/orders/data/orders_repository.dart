import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/limits.dart';
import '../../listings/data/listing.dart';
import 'order.dart';
import 'pending_requests.dart';

class OrdersRepository {
  const OrdersRepository(this._api, this._pending, this._now);

  final ApiClient _api;
  final PendingRequests _pending;
  final DateTime Function() _now;

  /// Asks to buy. Sends no price: the server copies it from the listing.
  ///
  /// If the answer to an earlier request for this listing was lost, this
  /// returns the order it made, even when the quantity is now another. The
  /// farmer may already have answered it.
  Future<Order> request(
    String userId,
    Listing listing,
    double quantityKg,
  ) async {
    Limits.check(Limits.isAmount(quantityKg));
    final earlier = await _pending.find(userId, listing.id);
    String? id;
    if (earlier != null) {
      if (earlier.quantityKg == quantityKg && !earlier.isOld) {
        id = earlier.id; // The server takes a repeat of the same request.
      } else {
        final order = await _findEarlier(earlier);
        if (order != null) return order;
      }
    }
    if (id == null) {
      // Not for a repeat: the first try may be what used up the stock.
      if (!listing.isAvailable(_now())) {
        throw const ApiException(ErrorCode.listingUnavailable);
      }
      if (quantityKg > listing.quantityRemainingKg) {
        throw const ApiException(ErrorCode.insufficientStock);
      }
      id = await _pending.create(userId, listing.id, quantityKg);
    }
    try {
      final order = await _api.send(
        'POST',
        'v1/orders',
        body: {'id': id, 'listingId': listing.id, 'quantityKg': quantityKg},
        decode: Order.fromJson,
      );
      await _pending.answered([id]);
      return order;
    } on ApiException catch (error) {
      final isRefused =
          !error.isRetryable && error.code != ErrorCode.unauthenticated;
      if (isRefused) await _pending.answered([id]);
      rethrow;
    }
  }

  /// Null when the earlier request never reached the server, or has ended
  /// long ago. Throws, and keeps the request, when the server cannot say.
  Future<Order?> _findEarlier(PendingRequest earlier) async {
    Order? order;
    try {
      order = await get(earlier.id);
    } on ApiException catch (error) {
      if (error.code != ErrorCode.notFound) rethrow;
    }
    await _pending.answered([earlier.id]);
    final isOver =
        order != null &&
        const {
          OrderStatus.expired,
          OrderStatus.declined,
          OrderStatus.cancelled,
        }.contains(order.statusAt(_now()));
    return earlier.isOld && isOver ? null : order;
  }

  Future<Page<Order>> list({String? cursor}) async {
    final page = await _api.send(
      'GET',
      'v1/orders',
      query: {'cursor': cursor},
      decode: (json) => Page.fromJson(json, Order.fromJson),
    );
    // The user can see these now, so asking again means a new request.
    await _pending.answered({for (final order in page.items) order.id});
    return page;
  }

  Future<Order> get(String id) =>
      _api.send('GET', 'v1/orders/$id', decode: Order.fromJson);

  Future<Order> act(String id, OrderAction action) =>
      _api.send('POST', 'v1/orders/$id/${action.name}', decode: Order.fromJson);
}

class ReviewsRepository {
  const ReviewsRepository(this._api);

  final ApiClient _api;

  Future<void> create(String orderId, int rating, String? comment) async {
    Limits.check(rating >= 1 && rating <= 5);
    Limits.check(comment == null || Limits.isText(comment));
    await _api.run(
      'POST',
      'v1/orders/$orderId/review',
      body: {'rating': rating, 'comment': ?comment},
    );
  }
}
