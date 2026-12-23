import 'package:material_ui/material_ui.dart';

import '../../../core/device/call_link.dart';
import '../../../core/device/map_link.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';
import '../../auth/widgets/phone_text.dart';
import '../data/order.dart';

/// The other person and the pickup place. The phone number and Call appear
/// only when the server sent them, which is while the order is accepted.
class OrderDetailContact extends StatelessWidget {
  const OrderDetailContact({
    super.key,
    required this.order,
    required this.status,
    required this.isBuyer,
  });

  final Order order;
  final OrderStatus status;
  final bool isBuyer;

  Future<void> _call(BuildContext context, String phone) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.callFailed(formatPhone(phone));
    if (await openDialler(phone)) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failed)));
  }

  Future<void> _showMap(BuildContext context, double lat, double lng) async {
    final messenger = ScaffoldMessenger.of(context);
    final failed = context.l10n.mapFailed;
    if (await openMap(lat, lng)) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(failed)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final other = order.counterpart;
    final contact = order.contact;
    // Nobody goes there once the order has ended.
    final isOpen =
        status == OrderStatus.requested || status == OrderStatus.accepted;
    final place = l10n.placeName(
      order.pickup.municipality,
      order.pickup.district,
    );
    return KisanCard(
      tinted: contact != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          Row(
            spacing: Gap.md,
            children: [
              InitialAvatar(name: other.name),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(other.name, style: text.titleLarge),
                    if (contact != null)
                      PhoneText(contact.phone)
                    else
                      Text(
                        l10n.placeName(other.municipality, other.district),
                        style: text.bodyMedium,
                      ),
                  ],
                ),
              ),
            ],
          ),
          if (isOpen)
            Text('${l10n.pickupPoint}: $place', style: text.bodyMedium),
          if (contact != null) ...[
            if (isBuyer) Text(l10n.cashOnHandover, style: text.bodyMedium),
            KisanButton(
              icon: Icons.call_rounded,
              label: l10n.call,
              onPressed: () => _call(context, contact.phone),
            ),
            // The exact pickup point, which only an accepted buyer gets.
            if (contact case (phone: _, :final lat?, :final lng?) when isBuyer)
              KisanButton(
                kind: KisanButtonKind.secondary,
                icon: Icons.map_outlined,
                label: l10n.showOnMap,
                onPressed: () => _showMap(context, lat, lng),
              ),
          ],
        ],
      ),
    );
  }
}
