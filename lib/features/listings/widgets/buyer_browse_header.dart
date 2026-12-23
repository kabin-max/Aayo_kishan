import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/language_button.dart';
import '../../../core/limits.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../l10n/l10n.dart';
import '../../auth/state/session_controller.dart';
import '../data/produce_type.dart';
import '../state/browse_filters.dart';
import 'buyer_distance_sheet.dart';
import 'buyer_format.dart';

/// Place and distance, language, search and categories.
class BuyerBrowseHeader extends ConsumerWidget {
  const BuyerBrowseHeader({super.key, required this.search});

  final TextEditingController search;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filters = ref.watch(browseFiltersProvider);
    final controller = ref.read(browseFiltersProvider.notifier);
    const place = _PlaceButton();
    const language = LanguageButton();
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: KisanColors.limestone,
        border: Border(bottom: kisanBorder),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gap.md,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                child: hasLargeText(context)
                    ? const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: Gap.sm,
                        children: [language, place],
                      )
                    : const Row(
                        spacing: Gap.sm,
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: place,
                            ),
                          ),
                          language,
                        ],
                      ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                child: _SearchField(text: search, onChanged: controller.search),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                child: Row(
                  spacing: Gap.sm,
                  children: [
                    for (final category in [null, ...ProduceCategory.values])
                      _CategoryChip(
                        label: context.l10n.category(category),
                        selected: category == filters.category,
                        onTap: () => controller.showCategory(category),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceButton extends ConsumerWidget {
  const _PlaceButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final radius = ref.watch(browseFiltersProvider.select((f) => f.radiusKm));
    final district = ref.watch(sessionProvider).profile?.district;
    // The phone's position may be outside the home district.
    final label = radius == null
        ? [?district, l10n.anyDistance].join(' · ')
        : '${l10n.nearMe} · ${l10n.withinKm(l10n.number(radius))}';
    return TextButton(
      onPressed: () => showDistanceSheet(context),
      style: TextButton.styleFrom(
        foregroundColor: KisanColors.ink,
        minimumSize: const Size.square(TapSize.min),
        padding: EdgeInsets.zero,
        alignment: Alignment.centerLeft,
        textStyle: Theme.of(context).textTheme.titleLarge,
        shape: const RoundedRectangleBorder(borderRadius: Corner.tile),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gap.xs,
        children: [
          const Icon(
            Icons.location_on_outlined,
            size: 20,
            color: KisanColors.sindoor,
          ),
          Flexible(child: Text(label)),
          const Icon(Icons.expand_more_rounded, size: 20),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.text, required this.onChanged});

  final TextEditingController text;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: text,
    builder: (context, value, _) => TextField(
      controller: text,
      onChanged: onChanged,
      maxLength: Limits.searchLength,
      textInputAction: TextInputAction.search,
      style: Theme.of(context).textTheme.bodyMedium,
      decoration: InputDecoration(
        hintText: context.l10n.searchHint,
        counterText: '',
        prefixIcon: const Icon(Icons.search_rounded, size: 22),
        suffixIcon: value.text.isEmpty
            ? null
            : IconButton(
                icon: Icon(
                  Icons.close_rounded,
                  size: 22,
                  semanticLabel: context.l10n.searchClear,
                ),
                onPressed: () {
                  text.clear();
                  onChanged('');
                },
              ),
      ),
    ),
  );
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? KisanColors.sindoor : KisanColors.card,
      shape: StadiumBorder(side: selected ? BorderSide.none : kisanBorder),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: TapSize.min,
            minWidth: TapSize.min,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Gap.lg,
              vertical: Gap.sm,
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium!.copyWith(
                  color: selected ? KisanColors.onSindoor : KisanColors.ink,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
