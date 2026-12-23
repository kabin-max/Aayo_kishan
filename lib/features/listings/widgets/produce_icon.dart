import 'package:flutter/widgets.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/widgets/kisan_icon.dart';

/// Drawings in `assets/icons` by produce type id, as in `backend/db/seed.sql`.
const _icons = {
  1: 'tomato',
  2: 'potato',
  3: 'onion',
  4: 'cauliflower',
  5: 'cabbage',
  6: 'mustard_greens',
  7: 'spinach',
  8: 'radish',
  9: 'carrot',
  10: 'cucumber',
  11: 'eggplant',
  12: 'okra',
  13: 'bitter_gourd',
  14: 'bottle_gourd',
  15: 'sponge_gourd',
  16: 'pumpkin',
  17: 'chilli',
  18: 'capsicum',
  19: 'green_beans',
  20: 'green_peas',
  21: 'garlic',
  22: 'ginger',
  23: 'coriander',
  24: 'mushroom',
};

/// A plain leaf for produce added to the database after this version.
String produceIconName(int produceTypeId) =>
    _icons[produceTypeId] ?? 'vegetable';

/// The line drawing of a vegetable. Always show its name beside it.
class ProduceIcon extends StatelessWidget {
  const ProduceIcon(
    this.produceTypeId, {
    super.key,
    this.size = 28,
    this.color = KisanColors.inkSoft,
  });

  final int produceTypeId;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      KisanIcon(produceIconName(produceTypeId), size: size, color: color);
}
