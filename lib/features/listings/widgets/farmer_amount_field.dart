import 'package:material_ui/material_ui.dart';

import '../../../core/format/numbers.dart';
import '../../../core/limits.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/number_stepper.dart';
import '../../../l10n/l10n.dart';
import 'farmer_amount_sheet.dart';

/// Kilograms or a price: buttons for quick steps, and a tap on the number to
/// type an exact one.
class FarmerAmountField extends StatelessWidget {
  const FarmerAmountField({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.start,
    required this.onChanged,
    required this.decreaseLabel,
    required this.increaseLabel,
    required this.typeLabel,
    required this.missing,
    this.isPrice = false,
  });

  static const _step = 5;

  final String label;
  final String unit;

  /// Null while the farmer has not chosen one. A dash is shown then.
  final double? value;

  /// What the first tap on a button gives.
  final int start;
  final ValueChanged<double> onChanged;
  final String decreaseLabel;
  final String increaseLabel;

  /// Read aloud on the number, and the title of the sheet for typing.
  final String typeLabel;

  /// Shown in the sheet when nothing usable was typed.
  final String missing;
  final bool isPrice;

  void _stepped(int from, int to) {
    if (value == null) return onChanged(start.toDouble());
    if (to <= 1) return onChanged(1);
    // Keeps to round numbers: 1 goes to 5, and 12.5 to 10 or 15.
    final fives = to > from ? to ~/ _step : (to / _step).ceil();
    onChanged((fives * _step).toDouble());
  }

  Future<void> _type(BuildContext context) async {
    final typed = await showModalBottomSheet<double>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FarmerAmountSheet(
        title: typeLabel,
        unit: unit,
        value: value,
        missing: missing,
      ),
    );
    if (typed != null) onChanged(typed);
  }

  @override
  Widget build(BuildContext context) {
    final nepali = context.l10n.isNepali;
    final value = this.value;
    final whole = value?.floor() ?? start;
    return Stack(
      children: [
        NumberStepper(
          label: label,
          unit: unit,
          value: whole,
          step: _step,
          max: Limits.maxAmount,
          valueColor: isPrice ? KisanColors.sindoor : KisanColors.ink,
          format: (_) =>
              value == null ? '–' : formatNumber(value, nepali: nepali),
          decreaseLabel: decreaseLabel,
          increaseLabel: increaseLabel,
          onChanged: (next) => _stepped(whole, next),
        ),
        // Over the number, between the two buttons.
        Positioned(
          left: TapSize.min + Gap.lg,
          right: TapSize.min + Gap.lg,
          bottom: Gap.xs,
          height: TapSize.button,
          child: Semantics(
            button: true,
            label: typeLabel,
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: Corner.tile,
                onTap: () => _type(context),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
