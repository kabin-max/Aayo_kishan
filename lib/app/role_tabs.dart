import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format/numbers.dart';
import '../core/providers.dart';
import '../core/widgets/kisan_nav_bar.dart';
import '../features/orders/data/order.dart';
import '../features/orders/state/orders_controller.dart';
import '../l10n/l10n.dart';

class FarmerTabs extends ConsumerWidget {
  const FarmerTabs({super.key, required this.tabs});

  final StatefulNavigationShell tabs;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final now = ref.watch(clockProvider)();
    final waiting =
        ref
            .watch(ordersProvider)
            .value
            ?.items
            .where((order) => order.statusAt(now) == OrderStatus.requested)
            .length ??
        0;
    return _TabFrame(
      tabs: tabs,
      items: [
        KisanTab(
          icon: Icons.inventory_2_outlined,
          selectedIcon: Icons.inventory_2_rounded,
          label: l10n.tabProduce,
        ),
        KisanTab(
          icon: Icons.notifications_outlined,
          selectedIcon: Icons.notifications_rounded,
          label: l10n.tabRequests,
          count: waiting,
          countLabel: formatNumber(waiting, nepali: l10n.isNepali),
        ),
        _profile(l10n),
      ],
    );
  }
}

class ConsumerTabs extends StatelessWidget {
  const ConsumerTabs({super.key, required this.tabs});

  final StatefulNavigationShell tabs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _TabFrame(
      tabs: tabs,
      items: [
        KisanTab(
          icon: Icons.storefront_outlined,
          selectedIcon: Icons.storefront_rounded,
          label: l10n.tabBrowse,
        ),
        KisanTab(
          icon: Icons.receipt_long_outlined,
          selectedIcon: Icons.receipt_long_rounded,
          label: l10n.tabOrders,
        ),
        _profile(l10n),
      ],
    );
  }
}

KisanTab _profile(AppLocalizations l10n) => KisanTab(
  icon: Icons.person_outline_rounded,
  selectedIcon: Icons.person_rounded,
  label: l10n.tabProfile,
);

/// Requests for a farmer, My orders for a buyer.
const _ordersTab = 1;

class _TabFrame extends ConsumerWidget {
  const _TabFrame({required this.tabs, required this.items});

  final StatefulNavigationShell tabs;
  final List<KisanTab> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: tabs,
    bottomNavigationBar: KisanNavBar(
      tabs: items,
      current: tabs.currentIndex,
      // Tapping the open tab again returns to its first page.
      onSelect: (index) {
        tabs.goBranch(index, initialLocation: index == tabs.currentIndex);
        if (index == _ordersTab && ref.read(serverOrdersProvider.exists)) {
          refreshOrdersQuietly(ref.read(serverOrdersProvider.notifier));
        }
      },
    ),
  );
}
