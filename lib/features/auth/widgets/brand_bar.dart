import 'package:material_ui/material_ui.dart';

import '../../../app/language_button.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../l10n/l10n.dart';

/// The app's name and the language button, above login and setup.
class BrandBar extends StatelessWidget {
  const BrandBar({super.key});

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: Gap.md,
    runSpacing: Gap.sm,
    children: [
      Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gap.sm,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: KisanColors.card,
              borderRadius: Corner.control,
              border: Border.fromBorderSide(kisanBorder),
            ),
            child: ClipRRect(
              borderRadius: Corner.control,
              child: Image.asset(
                'assets/images/logo.png',
                width: 44,
                height: 44,
                fit: BoxFit.contain,
                excludeFromSemantics: true,
              ),
            ),
          ),
          Flexible(
            child: Text(
              context.l10n.appName,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ],
      ),
      const LanguageButton(),
    ],
  );
}
