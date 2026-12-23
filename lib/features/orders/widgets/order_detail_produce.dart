import 'package:material_ui/material_ui.dart';

import '../../../core/format/numbers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/price_badge.dart';
import '../../../core/widgets/produce_photo.dart';
import '../../../l10n/l10n.dart';
import '../data/order.dart';

/// What was ordered, at which price, and the total.
class OrderDetailProduce extends StatelessWidget {
  const OrderDetailProduce({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final nepali = l10n.isNepali;
    final name = order.name(nepali: nepali);
    final quantity = l10n.quantityKg(
      formatNumber(order.quantityKg, nepali: nepali),
    );
    final price = l10n.pricePerKg(
      // Keeps "रु" and the number on the same line.
      formatRupees(order.pricePerKg, nepali: nepali).replaceAll(' ', '\u00A0'),
    );
    return KisanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          Row(
            spacing: Gap.md,
            children: [
              // The name stands beside it.
              ExcludeSemantics(
                child: ClipRRect(
                  borderRadius: Corner.control,
                  child: SizedBox.square(
                    dimension: 64,
                    child: ProducePhoto(url: order.photoUrl, label: name),
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, style: text.titleLarge),
                    Text(
                      '$quantity × $price',
                      style: text.bodyMedium!.copyWith(
                        color: KisanColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Divider(),
          if (order.serviceFee > 0)
            _amount(context, l10n.serviceFeeLabel, order.serviceFee),
          _amount(context, l10n.totalLabel, order.total, isTotal: true),
        ],
      ),
    );
  }

  Widget _amount(
    BuildContext context,
    String label,
    double amount, {
    bool isTotal = false,
  }) => Row(
    spacing: Gap.md,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelLarge),
      Expanded(
        child: Align(
          alignment: AlignmentDirectional.centerEnd,
          child: AmountText(
            formatRupees(amount, nepali: context.l10n.isNepali),
            style: isTotal ? NumberStyle.large : NumberStyle.medium,
          ),
        ),
      ),
    ],
  );
}
