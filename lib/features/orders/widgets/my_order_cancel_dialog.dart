import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../../listings/widgets/buyer_format.dart';
import '../data/order.dart';

/// Asks before cancelling, because it cannot be undone and the button sits in
/// a list that is scrolled with the thumb.
Future<bool> confirmCancel(BuildContext context, Order order) async {
  final l10n = context.l10n;
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: Text(l10n.cancelOrder),
      content: Text(
        '${order.name(nepali: l10n.isNepali)} · '
        '${l10n.quantityKg(l10n.number(order.quantityKg))}',
      ),
      actions: [
        KisanButtonPair(
          secondary: KisanButton(
            label: l10n.actionBack,
            kind: KisanButtonKind.secondary,
            onPressed: () => Navigator.pop(context, false),
          ),
          primary: KisanButton(
            label: l10n.cancelOrder,
            kind: KisanButtonKind.destructive,
            onPressed: () => Navigator.pop(context, true),
          ),
        ),
      ],
    ),
  );
  return sure ?? false;
}
