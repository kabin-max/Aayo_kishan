import 'package:material_ui/material_ui.dart';

import '../../../core/format/numbers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/price_badge.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../data/order.dart';

/// A buyer's request, with the buttons that fit its status. Tapping the card
/// opens the order.
class RequestCard extends StatelessWidget {
  const RequestCard({
    super.key,
    required this.order,
    required this.now,
    required this.sending,
    required this.onOpen,
    required this.onAction,
    required this.onCall,
  });

  final Order order;
  final DateTime now;

  /// While the server hears the answer. The buttons wait for it.
  final bool sending;
  final VoidCallback onOpen;
  final ValueChanged<OrderAction> onAction;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final status = order.statusAt(now);
    final kg = l10n.quantityKg(
      formatNumber(order.quantityKg, nepali: l10n.isNepali),
    );
    final isOpen =
        status == OrderStatus.requested || status == OrderStatus.accepted;
    return KisanCard(
      onTap: onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.sm,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: StatusPill(
              label: status == OrderStatus.requested
                  ? '${l10n.requestNew} · ${_timeLeft(l10n)}'
                  : l10n.orderStatus(status),
              tone: switch (status) {
                OrderStatus.requested => StatusTone.waiting,
                OrderStatus.accepted => StatusTone.good,
                _ => StatusTone.neutral,
              },
            ),
          ),
          // The total moves under the name when they do not fit side by side.
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.md,
            children: [
              Text(order.counterpart.name, style: text.titleLarge),
              AmountText(
                formatRupees(order.total, nepali: l10n.isNepali),
                color: status == OrderStatus.requested
                    ? KisanColors.sindoor
                    : KisanColors.ink,
              ),
            ],
          ),
          Text(
            '${order.name(nepali: l10n.isNepali)} · $kg',
            style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
          ),
          if (isOpen)
            // A tap beside a button, or on one that is waiting, must not open
            // the order.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              excludeFromSemantics: true,
              onTap: () {},
              child: Padding(
                padding: const EdgeInsets.only(top: Gap.xs),
                child: status == OrderStatus.requested
                    ? _answer(l10n)
                    : _handOver(l10n),
              ),
            ),
        ],
      ),
    );
  }

  Widget _answer(AppLocalizations l10n) => KisanButtonPair(
    secondary: KisanButton(
      label: l10n.declineOrder,
      kind: KisanButtonKind.secondary,
      onPressed: sending ? null : () => onAction(OrderAction.decline),
    ),
    primary: KisanButton(
      label: l10n.acceptOrder,
      onPressed: sending ? null : () => onAction(OrderAction.accept),
    ),
  );

  Widget _handOver(AppLocalizations l10n) => KisanButtonPair(
    secondary: KisanButton(
      label: l10n.call,
      icon: Icons.call_rounded,
      kind: KisanButtonKind.secondary,
      onPressed: sending ? null : onCall,
    ),
    primary: KisanButton(
      label: l10n.completeOrder,
      icon: Icons.check_circle_outline_rounded,
      kind: KisanButtonKind.success,
      onPressed: sending ? null : () => onAction(OrderAction.complete),
    ),
  );

  String _timeLeft(AppLocalizations l10n) {
    final left = order.expiresAt.difference(now);
    String number(int value) => formatNumber(value, nepali: l10n.isNepali);
    return left.inHours > 0
        ? l10n.hoursLeft(number(left.inHours))
        : l10n.minutesLeft(number(left.inMinutes.clamp(1, 59)));
  }
}
