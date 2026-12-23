import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';

/// Boxes in the shape of the status, produce and contact cards.
class OrderDetailLoading extends StatelessWidget {
  const OrderDetailLoading({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.loading,
    liveRegion: true,
    child: ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: const [
        Skeleton(height: 132, radius: 16),
        SizedBox(height: Gap.lg),
        Skeleton(height: 160, radius: 16),
        SizedBox(height: Gap.lg),
        Skeleton(height: 112, radius: 16),
      ],
    ),
  );
}
