import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

class KisanTab {
  const KisanTab({
    required this.icon,
    required this.selectedIcon,
    required this.label,
    this.count = 0,
    this.countLabel,
  }) : assert(count == 0 || countLabel != null);

  final IconData icon;
  final IconData selectedIcon;
  final String label;

  /// Shown on the icon when above zero, such as unanswered requests.
  final int count;

  /// The count as shown, in the user's digits.
  final String? countLabel;
}

/// The bottom tabs. Each stays at least 64 dp high and grows with the text.
class KisanNavBar extends StatelessWidget {
  const KisanNavBar({
    super.key,
    required this.tabs,
    required this.current,
    required this.onSelect,
  });

  final List<KisanTab> tabs;
  final int current;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: KisanColors.card,
      shape: const Border(top: kisanBorder),
      child: SafeArea(
        top: false,
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, tab) in tabs.indexed)
                Expanded(child: _tab(context, index, tab)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index, KisanTab tab) {
    final selected = index == current;
    final color = selected ? KisanColors.sindoor : KisanColors.inkSoft;
    return MergeSemantics(
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          onTap: () => onSelect(index),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Gap.xs,
                vertical: Gap.sm,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: Gap.xs,
                children: [
                  Badge(
                    isLabelVisible: tab.count > 0,
                    backgroundColor: KisanColors.sindoor,
                    textColor: KisanColors.onSindoor,
                    largeSize: 20,
                    textStyle: NumberStyle.small.copyWith(
                      fontSize: 13,
                      height: 1.2,
                    ),
                    label: Text(tab.countLabel ?? ''),
                    child: Icon(
                      selected ? tab.selectedIcon : tab.icon,
                      size: 24,
                      color: color,
                    ),
                  ),
                  Text(
                    tab.label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall!
                        .copyWith(color: color),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
