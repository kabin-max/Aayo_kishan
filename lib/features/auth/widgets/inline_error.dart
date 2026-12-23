import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';

/// What went wrong and what to do next, beside the button that failed. Screen
/// readers announce it.
class InlineError extends StatelessWidget {
  const InlineError(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: KisanColors.errorTint,
        borderRadius: Corner.control,
      ),
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: Row(
          spacing: Gap.sm,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 20,
              color: KisanColors.onErrorTint,
            ),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyLarge!
                    .copyWith(color: KisanColors.onErrorTint),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
