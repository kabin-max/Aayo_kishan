import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

enum StatusTone { waiting, good, neutral, bad }

/// A status in words on a tint, so colour never carries the meaning alone.
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.tone});

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      StatusTone.waiting => (
        KisanColors.warningTint,
        KisanColors.onWarningTint,
      ),
      StatusTone.good => (KisanColors.successTint, KisanColors.onSuccessTint),
      StatusTone.neutral => (KisanColors.tintStrong, KisanColors.ink),
      StatusTone.bad => (KisanColors.errorTint, KisanColors.onErrorTint),
    };
    return DecoratedBox(
      decoration: BoxDecoration(color: background, borderRadius: Corner.pill),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.md,
          vertical: Gap.xs,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall!
              .copyWith(color: foreground),
        ),
      ),
    );
  }
}
