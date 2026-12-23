import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/kisan_colors.dart';

/// A line drawing from `assets/icons`, such as `tomato` or `role_farmer`.
class KisanIcon extends StatelessWidget {
  const KisanIcon(
    this.name, {
    super.key,
    this.size = 28,
    this.color = KisanColors.inkSoft,
  });

  final String name;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    'assets/icons/$name.svg',
    width: size,
    height: size,
    colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}
