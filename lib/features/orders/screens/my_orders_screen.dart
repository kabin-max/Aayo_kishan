import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/device/call_link.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/l10n.dart';
import '../../listings/widgets/buyer_format.dart';
import '../../listings/widgets/buyer_load_more.dart';
import '../data/order.dart';
import '../state/order_actions.dart';
import '../state/orders_controller.dart';
import '../widgets/my_order_cancel_dialog.dart';
import '../widgets/my_order_card.dart';

/// The buyer's orders, the ones that need something first.
class MyOrdersScreen extends ConsumerStatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  ConsumerState<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends ConsumerState<MyOrdersScreen> {
  /// Keeps "time left" right, and lets a request expire on screen.
  late final Timer _minute;

  @override
  void initState() {
    super.initState();
    _minute = Timer.periodic(
      const Duration(minutes: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _minute.cancel();
    super.dispose();
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  Future<void> _reload() async {
    try {
      await ref.read(serverOrdersProvider.notifier).refresh();
    } on ApiException catch (error) {
      // Without orders to show, the screen itself says what is wrong.
      if (!mounted || ref.read(ordersProvider).hasError) return;
      _say(context.l10n.errorFrom(error));
    }
  }

  void _open(Order order) => context.push(Routes.order(order.id));

  Future<void> _call(Order order) async {
    final phone = order.contact?.phone;
    if (phone == null) return _open(order);
    if (await openDialler(phone) || !mounted) return;
    _say(context.l10n.callFailed(phone));
  }

  Future<void> _cancel(Order order) async {
    if (!await confirmCancel(context, order) || !mounted) return;
    try {
      await ref
          .read(orderActionsProvider.notifier)
          .run(order.id, OrderAction.cancel);
      if (mounted) _say(context.l10n.statusCancelled);
    } on ApiException catch (error) {
      if (mounted) _say(context.l10n.errorFrom(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final orders = ref.watch(ordersProvider);
    final page = orders.value;
    // Only once every page is here.
    final count = page != null && !page.hasMore && page.items.isNotEmpty
        ? l10n.ordersCount(l10n.number(page.items.length))
        : null;
    final large = hasLargeText(context);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KisanHeader(
            title: l10n.myOrdersTitle,
            subtitle: large ? count : null,
            trailing: large || count == null
                ? null
                : Text(
                    count,
                    style: Theme.of(context).textTheme.labelSmall!
                        .copyWith(color: KisanColors.inkSoft),
                  ),
          ),
          const OfflineBanner(),
          Expanded(child: _content(orders)),
        ],
      ),
    );
  }

  Widget _content(AsyncValue<Paged<Order>> orders) {
    final l10n = context.l10n;
    final page = orders.value;
    if (page == null) {
      final error = orders.error;
      if (error == null || orders.isLoading) return const MyOrderSkeletons();
      return StateMessage(
        icon: Icons.cloud_off_rounded,
        title: l10n.loadFailed,
        body: l10n.errorFrom(error),
        actionLabel: l10n.actionRetry,
        onAction: _reload,
      );
    }
    return RefreshIndicator(
      color: KisanColors.sindoor,
      onRefresh: _reload,
      child: page.items.isEmpty && !page.hasMore ? _empty() : _list(page),
    );
  }

  /// Scrolls so that it can still be pulled to refresh.
  Widget _empty() => CustomScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: StateMessage(
          icon: Icons.receipt_long_outlined,
          title: context.l10n.myOrdersEmpty,
          body: context.l10n.myOrdersEmptyBody,
          actionLabel: context.l10n.goToBrowse,
          onAction: () => context.go(Routes.browse),
        ),
      ),
    ],
  );

  Widget _list(Paged<Order> page) {
    final now = ref.read(clockProvider)();
    final items = _sorted(page.items, now);
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(Gap.lg),
      itemCount: items.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: Gap.lg),
      itemBuilder: (context, index) {
        if (index == items.length) {
          return BuyerLoadMore(
            page: page,
            onLoad: ref.read(serverOrdersProvider.notifier).loadMore,
          );
        }
        final order = items[index];
        return MyOrderCard(
          key: ValueKey(order.id),
          order: order,
          now: now,
          onOpen: () => _open(order),
          onCall: () => _call(order),
          onCancel: () => _cancel(order),
        );
      },
    );
  }

  /// Accepted, waiting, finished, then the rest. Newest first in each group,
  /// as the server sends them.
  List<Order> _sorted(List<Order> orders, DateTime now) {
    int rank(Order order) => switch (order.statusAt(now)) {
      OrderStatus.accepted => 0,
      OrderStatus.requested => 1,
      OrderStatus.completed => 2,
      OrderStatus.declined || OrderStatus.cancelled || OrderStatus.expired => 3,
    };
    return [
      for (var group = 0; group < 4; group++)
        ...orders.where((order) => rank(order) == group),
    ];
  }
}
