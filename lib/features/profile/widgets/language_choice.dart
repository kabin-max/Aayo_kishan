import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';
import '../../auth/state/session_controller.dart';
import '../state/locale_controller.dart';

/// Nepali or English. A tap changes the app at once.
class LanguageChoice extends ConsumerWidget {
  const LanguageChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final current = ref.watch(localeProvider).languageCode;

    Widget choice(String language, String label) {
      final selected = language == current;
      return MergeSemantics(
        child: Semantics(
          inMutuallyExclusiveGroup: true,
          checked: selected,
          child: KisanCard(
            selected: selected,
            radius: Corner.control,
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.md,
              vertical: Gap.xs,
            ),
            onTap: () =>
                ref.read(sessionProvider.notifier).changeLanguage(language),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: TapSize.min),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: Gap.xs,
                children: [
                  if (selected)
                    const Icon(
                      Icons.check_rounded,
                      size: 20,
                      color: KisanColors.sindoor,
                    ),
                  Flexible(child: Text(label, style: text.labelLarge)),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final nepali = choice('ne', l10n.languageNepali);
    final english = choice('en', l10n.languageEnglish);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        Text(l10n.languageLabel, style: text.labelMedium),
        if (MediaQuery.textScalerOf(context).scale(10) > 12) ...[
          nepali,
          english,
        ] else
          Row(
            spacing: Gap.md,
            children: [
              Expanded(child: nepali),
              Expanded(child: english),
            ],
          ),
      ],
    );
  }
}
