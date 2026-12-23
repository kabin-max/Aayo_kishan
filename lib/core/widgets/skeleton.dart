import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';

/// A still placeholder shown while content loads. It does not shimmer, which
/// keeps cheap phones smooth and follows the no-decorative-motion rule. Screens
/// announce loading themselves, because this is hidden from screen readers.
class Skeleton extends StatelessWidget {
  const Skeleton({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: width ?? double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: KisanColors.skeleton,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}
