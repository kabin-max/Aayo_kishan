import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

/// Kisan's signature element: the price stamped on the produce photo.
class PriceBadge extends StatelessWidget {
  const PriceBadge({super.key, required this.price, this.large = false});

  /// Already formatted with its unit, for example "रु ८० / किलो".
  final String price;
  final bool large;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const ShapeDecoration(
        color: KisanColors.card,
        shape: StadiumBorder(side: kisanBorder),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: large ? Gap.lg : Gap.md,
          vertical: Gap.xs,
        ),
        child: AmountText(
          price,
          style: large ? NumberStyle.large : NumberStyle.medium,
        ),
      ),
    );
  }
}

/// A price or total on one line. It shrinks instead of cutting off digits.
class AmountText extends StatelessWidget {
  const AmountText(
    this.text, {
    super.key,
    this.style,
    this.color = KisanColors.sindoor,
  });

  final String text;
  final TextStyle? style;
  final Color color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Text(
      text,
      softWrap: false,
      style: (style ?? NumberStyle.large).copyWith(color: color),
    ),
  );
}
