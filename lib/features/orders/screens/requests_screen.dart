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
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/l10n.dart';
import '../../auth/widgets/phone_text.dart';
import '../../listings/widgets/farmer_parts.dart';
import '../../profile/widgets/confirm_dialog.dart';
import '../data/order.dart';
import '../state/order_actions.dart';
import '../state/orders_controller.dart';
import '../widgets/request_card.dart';

class RequestsScreen extends ConsumerStatefulWidget {
  const RequestsScreen({super.key});

  @override
  ConsumerState<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends ConsumerState<RequestsScreen> {
  late final Timer _minute;

  @override
  void initState() {
    super.initState();
    // Keeps the time left right, and moves expired requests down.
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

  Future<void> _refresh() =>
      refreshOrTell(context, ref.read(serverOrdersProvider.notifier).refresh);

  void _open(Order order) => unawaited(context.push(Routes.order(order.id)));

  Future<void> _act(Order order, OrderAction action) async {
    final l10n = context.l10n;
    if (action == OrderAction.decline) {
      final agreed = await confirm(
        context,
        title: l10n.declineOrder,
        body: l10n.declineOrderConfirm,
        action: l10n.declineOrder,
        kind: KisanButtonKind.destructive,
      );
      if (!agreed || !mounted) return;
    }
    if (action == OrderAction.complete) {
      final agreed = await confirm(
        context,
        title: l10n.completeOrder,
        body: l10n.completeOrderConfirm,
        action: l10n.completeOrder,
        kind: KisanButtonKind.success,
      );
      if (!agreed || !mounted) return;
    }
    try {
      await ref.read(orderActionsProvider.notifier).run(order.id, action);
    } on ApiException catch (error) {
      if (mounted) showNote(context, context.l10n.error(error.code));
    }
  }

  Future<void> _call(Order order) async {
    final phone = order.contact?.phone;
    if (phone == null) return _open(order);
    final opened = await openDialler(phone);
    if (!opened && mounted) {
      showNote(context, context.l10n.callFailed(formatPhone(phone)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final orders = ref.watch(ordersProvider);
    final page = orders.value;
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KisanHeader(title: l10n.requestsTitle, subtitle: l10n.requestsHint),
          const OfflineBanner(),
          Expanded(
            child: page == null
                ? orders.hasError && !orders.isLoading
                      ? StateMessage(
                          icon: Icons.cloud_off_rounded,
                          title: l10n.loadFailed,
                          body: l10n.errorFrom(orders.error!),
                          actionLabel: l10n.actionRetry,
                          onAction: () => ref.invalidate(serverOrdersProvider),
                        )
                      : const SingleChildScrollView(
                          padding: EdgeInsets.all(Gap.lg),
                          child: CardSkeletons(height: 184),
                        )
                : page.items.isEmpty && !page.hasMore
                ? StateMessage(
                    icon: Icons.notifications_none_rounded,
                    title: l10n.requestsEmpty,
                    body: l10n.requestsEmptyBody,
                    actionLabel: l10n.actionRefresh,
                    onAction: _refresh,
                  )
                : RefreshIndicator(onRefresh: _refresh, child: _list(page)),
          ),
        ],
      ),
    );
  }

  Widget _list(Paged<Order> page) {
    final l10n = context.l10n;
    final now = ref.watch(clockProvider)();
    final sending = ref.watch(orderActionsProvider);
    final fresh = <Order>[];
    final accepted = <Order>[];
    final older = <Order>[];
    for (final order in page.items) {
      switch (order.statusAt(now)) {
        case OrderStatus.requested:
          fresh.add(order);
        case OrderStatus.accepted:
          accepted.add(order);
        default:
          older.add(order);
      }
    }
    Widget card(Order order) => RequestCard(
      key: ValueKey(order.id),
      order: order,
      now: now,
      sending: sending.containsKey(order.id),
      onOpen: () => _open(order),
      onAction: (action) => _act(order, action),
      onCall: () => _call(order),
    );
    final rows = <Widget>[
      ...fresh.map(card),
      if (accepted.isNotEmpty) SectionTitle(l10n.requestsToHandOver),
      ...accepted.map(card),
      if (older.isNotEmpty) SectionTitle(l10n.requestsOlder),
      ...older.map(card),
      if (page.hasMore)
        NextPage(
          key: ValueKey(page.nextCursor),
          page: page,
          onLoad: ref.read(serverOrdersProvider.notifier).loadMore,
        ),
    ];
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(Gap.lg),
      itemCount: rows.length,
      itemBuilder: (context, index) => rows[index],
      separatorBuilder: (context, index) => const SizedBox(height: Gap.lg),
    );
  }
}
