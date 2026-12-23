import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/theme/kisan_colors.dart';
import '../core/theme/kisan_theme.dart';
import '../features/profile/state/locale_controller.dart';

/// Switches between Nepali and English with one tap.
class LanguageButton extends ConsumerWidget {
  const LanguageButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nepali = ref.watch(localeProvider).languageCode == 'ne';
    return OutlinedButton.icon(
      onPressed: () =>
          ref.read(localeProvider.notifier).use(nepali ? 'en' : 'ne'),
      icon: const Icon(Icons.translate_rounded, size: 18),
      // Names the language it switches to, in that language.
      label: Text(nepali ? 'English' : 'नेपाली'),
      style: OutlinedButton.styleFrom(
        backgroundColor: KisanColors.card,
        foregroundColor: KisanColors.ink,
        minimumSize: const Size.square(TapSize.min),
        padding: const EdgeInsets.symmetric(horizontal: Gap.md),
        side: kisanBorder,
        shape: const StadiumBorder(),
        textStyle: Theme.of(context).textTheme.labelSmall,
      ),
    );
  }
}
