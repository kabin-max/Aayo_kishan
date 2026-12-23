import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

/// A flat white box with a warm border. The design uses no shadows.
class KisanCard extends StatelessWidget {
  const KisanCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.lg),
    this.onTap,
    this.tinted = false,
    this.selected = false,
    this.radius = Corner.card,
  });

  final Widget child;

  /// Use [EdgeInsets.zero] when a photo reaches the edges.
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;

  /// For totals, contacts and summaries.
  final bool tinted;

  /// For a choice such as a role or a vegetable.
  final bool selected;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: tinted || selected ? KisanColors.tint : KisanColors.card,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected ? kisanSelectedBorder : kisanBorder,
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}
