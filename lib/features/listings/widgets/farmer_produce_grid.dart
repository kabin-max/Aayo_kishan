import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../data/produce_type.dart';
import 'produce_icon.dart';

/// Chooses the vegetable by picture. The common ones come first, and the rest
/// open with one tap.
class FarmerProduceGrid extends StatefulWidget {
  const FarmerProduceGrid({
    super.key,
    required this.types,
    required this.selectedId,
    required this.onSelect,
  });

  final List<ProduceType> types;
  final int? selectedId;
  final ValueChanged<int> onSelect;

  @override
  State<FarmerProduceGrid> createState() => _FarmerProduceGridState();
}

class _FarmerProduceGridState extends State<FarmerProduceGrid> {
  static const _common = 6;
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final types = widget.types;
    final all =
        _showAll ||
        types.length <= _common ||
        types.skip(_common).any((type) => type.id == widget.selectedId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        _Grid(
          children: [
            for (final type in all ? types : types.take(_common))
              _tile(context, type),
          ],
        ),
        if (!all)
          KisanButton(
            label: context.l10n.produceShowAll,
            icon: Icons.expand_more_rounded,
            kind: KisanButtonKind.secondary,
            onPressed: () => setState(() => _showAll = true),
          ),
      ],
    );
  }

  Widget _tile(BuildContext context, ProduceType type) {
    final selected = type.id == widget.selectedId;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: KisanCard(
          radius: Corner.tile,
          selected: selected,
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.xs,
            vertical: Gap.sm,
          ),
          onTap: () => widget.onSelect(type.id),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: Gap.xs,
              children: [
                ProduceIcon(
                  type.id,
                  color: selected ? KisanColors.sindoor : KisanColors.inkSoft,
                ),
                Text(
                  type.name(nepali: context.l10n.isNepali),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Three in a row, or two with large text. Rows are as high as their longest
/// name needs.
class _Grid extends StatelessWidget {
  const _Grid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final columns = MediaQuery.textScalerOf(context).scale(10) > 13 ? 2 : 3;
    return Column(
      spacing: Gap.sm,
      children: [
        for (var start = 0; start < children.length; start += columns)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gap.sm,
              children: [
                for (var i = start; i < start + columns; i++)
                  Expanded(
                    child: i < children.length
                        ? children[i]
                        : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The grid while the vegetables load.
class FarmerProduceGridSkeleton extends StatelessWidget {
  const FarmerProduceGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.loading,
    child: _Grid(children: List.filled(6, const Skeleton(height: 88))),
  );
}
