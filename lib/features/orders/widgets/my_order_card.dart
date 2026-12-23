import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/price_badge.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../../listings/widgets/buyer_format.dart';
import '../../profile/data/profile.dart';
import '../data/order.dart';

/// One of the buyer's orders, with what the buyer can do about it now.
class MyOrderCard extends StatelessWidget {
  const MyOrderCard({
    super.key,
    required this.order,
    required this.now,
    required this.onOpen,
    required this.onCall,
    required this.onCancel,
  });

  final Order order;
  final DateTime now;
  final VoidCallback onOpen;
  final VoidCallback onCall;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final status = order.statusAt(now);
    final isOpen =
        status == OrderStatus.accepted || status == OrderStatus.requested;
    final amount = AmountText(
      l10n.rupees(order.total),
      color: isOpen ? KisanColors.sindoor : KisanColors.ink,
    );
    final facts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gap.xs,
      children: [
        StatusPill(label: _statusText(l10n, status), tone: _tone(status)),
        Text(
          '${order.name(nepali: l10n.isNepali)} · '
          '${l10n.quantityKg(l10n.number(order.quantityKg))}',
          style: text.titleLarge,
        ),
        Text(
          '${order.counterpart.name} · ${order.counterpart.municipality}',
          style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
        ),
      ],
    );
    return KisanCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          if (hasLargeText(context)) ...[
            facts,
            Align(alignment: Alignment.centerLeft, child: amount),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.sm,
              children: [
                Expanded(child: facts),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: amount,
                ),
              ],
            ),
          ?_actions(l10n, status),
        ],
      ),
    );
  }

  Widget? _actions(AppLocalizations l10n, OrderStatus status) {
    if (status == OrderStatus.accepted) {
      return KisanButtonPair(
        secondary: KisanButton(
          label: l10n.orderDetails,
          kind: KisanButtonKind.secondary,
          onPressed: onOpen,
        ),
        primary: KisanButton(
          label: l10n.call,
          icon: Icons.call_rounded,
          onPressed: onCall,
        ),
      );
    }
    if (status == OrderStatus.requested) {
      return KisanButton(
        label: l10n.cancelOrder,
        kind: KisanButtonKind.secondary,
        onPressed: onCancel,
      );
    }
    if (order.canReview(UserRole.consumer)) {
      return KisanButton(
        label: l10n.rateFarmer,
        icon: Icons.star_rounded,
        kind: KisanButtonKind.secondary,
        onPressed: onOpen,
      );
    }
    return null;
  }

  String _statusText(AppLocalizations l10n, OrderStatus status) {
    final label = l10n.orderStatus(status);
    if (status != OrderStatus.requested) return label;
    final left = order.expiresAt.difference(now);
    final time = left.inHours >= 1
        ? l10n.hoursLeft(l10n.number(left.inHours))
        : l10n.minutesLeft(l10n.number(left.inMinutes + 1));
    return '$label · ${unbroken(time)}';
  }

  StatusTone _tone(OrderStatus status) => switch (status) {
    OrderStatus.requested => StatusTone.waiting,
    OrderStatus.accepted => StatusTone.good,
    OrderStatus.declined => StatusTone.bad,
    OrderStatus.completed ||
    OrderStatus.cancelled ||
    OrderStatus.expired => StatusTone.neutral,
  };
}

/// The shape of the list while it loads.
class MyOrderSkeletons extends StatelessWidget {
  const MyOrderSkeletons({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.loading,
    liveRegion: true,
    child: ListView.separated(
      padding: const EdgeInsets.all(Gap.lg),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: Gap.lg),
      itemBuilder: (_, _) => const KisanCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Gap.sm,
          children: [
            Skeleton(width: 130, height: 28, radius: 14),
            Skeleton(width: 180, height: 22),
            Skeleton(width: 150, height: 18),
            Skeleton(height: 52, radius: 12),
          ],
        ),
      ),
    ),
  );
}
