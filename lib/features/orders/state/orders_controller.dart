import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/providers.dart';
import '../../../core/state/paged_controller.dart';
import '../../auth/state/session_controller.dart';
import '../data/order.dart';
import 'order_actions.dart';

/// Orders as the server last sent them. Screens use [ordersProvider].
final serverOrdersProvider =
    AsyncNotifierProvider<OrdersController, Paged<Order>>(
      OrdersController.new,
      retry: noRetry,
    );

/// The list to show: My orders for a buyer, Requests for a farmer. An answer
/// being sent already shows its new status.
final ordersProvider = Provider<AsyncValue<Paged<Order>>>((ref) {
  final pending = ref.watch(orderActionsProvider);
  return ref
      .watch(serverOrdersProvider)
      .whenData(
        (page) =>
            page.withItems([for (final o in page.items) _apply(o, pending)]),
      );
});

/// Fetches the orders again without disturbing the screen, when their tab or the
/// app is opened. A failure keeps what is shown.
Future<void> refreshOrdersQuietly(OrdersController orders) async {
  try {
    await orders.refresh();
  } on ApiException {
    return;
  }
}

/// One order as the server last sent it. Refresh by invalidating it.
final serverOrderProvider = AsyncNotifierProvider.autoDispose
    .family<OrderController, Order, String>(
      OrderController.new,
      retry: noRetry,
    );

/// One order to show, for Order detail.
final orderProvider = Provider.autoDispose.family<AsyncValue<Order>, String>((
  ref,
  id,
) {
  final pending = ref.watch(orderActionsProvider);
  return ref
      .watch(serverOrderProvider(id))
      .whenData((order) => _apply(order, pending));
});

Order _apply(Order order, Map<String, OrderStatus> pending) =>
    order.copyWith(status: pending[order.id]);

class OrdersController extends PagedController<Order> {
  /// What [put] brought in. A list request that started earlier may still
  /// arrive with older versions.
  final _latest = <String, Order>{};

  @override
  Future<Paged<Order>> build() {
    ref.watch(userIdProvider);
    ref.onDispose(_latest.clear);
    return start();
  }

  @override
  Object idOf(Order item) => item.id;

  /// Keeps an order placed while the list was loading.
  @override
  Future<Paged<Order>> loadFirst() async {
    final before = _latest.keys.toSet();
    final page = await super.loadFirst();
    final loaded = {for (final o in page.items) o.id};
    return page.withItems([
      for (final MapEntry(:key, :value) in _latest.entries)
        if (!before.contains(key) && !loaded.contains(key)) value,
      ...page.items,
    ]);
  }

  @override
  Future<Page<Order>> fetch(String? cursor) async {
    final page = await ref.read(ordersRepositoryProvider).list(cursor: cursor);
    return Page([for (final o in page.items) _newest(o)], page.nextCursor);
  }

  Order _newest(Order order) {
    final known = _latest[order.id];
    return known != null && known.updatedAt.isAfter(order.updatedAt)
        ? known
        : order;
  }

  /// Takes in one order the server just sent, on top if it is new.
  void put(Order order) {
    final newest = _latest[order.id] = _newest(order);
    final page = state.value;
    if (page == null || state.isLoading) return;
    final isKnown = page.items.any((o) => o.id == order.id);
    state = AsyncData(
      page.withItems([
        if (!isKnown) newest,
        for (final o in page.items) o.id == order.id ? newest : o,
      ]),
    );
  }
}

class OrderController extends AsyncNotifier<Order> {
  OrderController(this.id);

  final String id;

  @override
  Future<Order> build() {
    ref.watch(userIdProvider);
    return ref.watch(ordersRepositoryProvider).get(id);
  }

  void put(Order order) => state = AsyncData(order);
}
