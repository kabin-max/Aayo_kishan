import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../../auth/widgets/inline_error.dart';
import '../../profile/data/profile.dart';
import '../../profile/widgets/confirm_dialog.dart';
import '../data/order.dart';
import '../state/order_actions.dart';

/// What this person can do with the order now: answer it, mark it done or
/// cancel it. A buyer whose request ended is sent back to the produce.
class OrderDetailActions extends ConsumerStatefulWidget {
  const OrderDetailActions({
    super.key,
    required this.order,
    required this.role,
  });

  final Order order;
  final UserRole role;

  @override
  ConsumerState<OrderDetailActions> createState() => _OrderDetailActionsState();
}

class _OrderDetailActionsState extends ConsumerState<OrderDetailActions> {
  String? _error;

  Future<void> _run(OrderAction action) async {
    setState(() => _error = null);
    try {
      await ref
          .read(orderActionsProvider.notifier)
          .run(widget.order.id, action);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = context.l10n.errorFrom(error));
    }
  }

  Future<void> _decline() async {
    final l10n = context.l10n;
    final agreed = await confirm(
      context,
      title: l10n.declineOrderConfirm,
      action: l10n.declineOrder,
      kind: KisanButtonKind.destructive,
    );
    if (agreed && mounted) await _run(OrderAction.decline);
  }

  Future<void> _complete() async {
    final l10n = context.l10n;
    final agreed = await confirm(
      context,
      title: l10n.completeOrderConfirm,
      action: l10n.completeOrder,
      kind: KisanButtonKind.success,
    );
    if (agreed && mounted) await _run(OrderAction.complete);
  }

  Future<void> _cancel() async {
    final label = context.l10n.cancelOrder;
    final agreed = await confirm(
      context,
      title: '$label?',
      action: label,
      kind: KisanButtonKind.destructive,
    );
    if (agreed && mounted) await _run(OrderAction.cancel);
  }

  @override
  Widget build(BuildContext context) {
    // The new status already shows, but the server has not answered yet.
    final isSending = ref.watch(
      orderActionsProvider.select((sent) => sent.containsKey(widget.order.id)),
    );
    final buttons = isSending ? null : _buttons();
    if (buttons == null && _error == null) return const SizedBox.shrink();
    return Padding(
      // Here, so that no gap stays when there is nothing to do.
      padding: const EdgeInsets.only(bottom: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [if (_error case final error?) InlineError(error), ?buttons],
      ),
    );
  }

  Widget? _buttons() {
    final l10n = context.l10n;
    final now = ref.read(clockProvider)();
    final actions = widget.order.actionsFor(widget.role, now);
    if (actions.contains(OrderAction.accept)) {
      return KisanButtonPair(
        secondary: KisanButton(
          kind: KisanButtonKind.secondary,
          label: l10n.declineOrder,
          onPressed: _decline,
        ),
        primary: KisanButton(
          label: l10n.acceptOrder,
          onPressed: () => _run(OrderAction.accept),
        ),
      );
    }
    if (actions.contains(OrderAction.complete)) {
      return KisanButton(
        kind: KisanButtonKind.success,
        icon: Icons.check_rounded,
        label: l10n.completeOrder,
        onPressed: _complete,
      );
    }
    if (actions.contains(OrderAction.cancel)) {
      return KisanButton(
        kind: KisanButtonKind.destructive,
        label: l10n.cancelOrder,
        onPressed: _cancel,
      );
    }
    final isOver = const {
      OrderStatus.declined,
      OrderStatus.expired,
      OrderStatus.cancelled,
    }.contains(widget.order.statusAt(now));
    if (isOver && widget.role != UserRole.farmer) {
      return KisanButton(
        label: l10n.goToBrowse,
        onPressed: () => context.go(Routes.browse),
      );
    }
    return null;
  }
}
