import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';
import 'price_badge.dart';

/// Sets kilograms or a price without typing. Holding a button speeds up, so
/// large amounts stay quick to reach.
class NumberStepper extends StatelessWidget {
  const NumberStepper({
    super.key,
    required this.label,
    required this.unit,
    required this.value,
    required this.onChanged,
    required this.format,
    required this.decreaseLabel,
    required this.increaseLabel,
    this.min = 1,
    this.max = 100000,
    this.step = 1,
    this.valueColor = KisanColors.ink,
  });

  final String label;
  final String unit;
  final int value;
  final ValueChanged<int> onChanged;
  final String Function(int value) format;

  /// Read aloud by screen readers. Name the field, such as "Increase price".
  final String decreaseLabel;
  final String increaseLabel;
  final int min;
  final int max;
  final int step;

  /// Sindoor for prices.
  final Color valueColor;

  void _change(int delta) {
    final next = (value + delta).clamp(min, max);
    if (next != value) onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    // The label sits on its own line so it never squeezes the number when the
    // phone's font size is turned up.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: text.labelMedium),
        const SizedBox(height: Gap.sm),
        DecoratedBox(
          decoration: BoxDecoration(
            color: KisanColors.card,
            borderRadius: Corner.control,
            border: Border.all(color: KisanColors.lineStrong, width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(Gap.xs + 1.5),
            child: Row(
              spacing: Gap.sm,
              children: [
                _StepButton(
                  icon: Icons.remove_rounded,
                  label: decreaseLabel,
                  onStep: value > min
                      ? (times) => _change(-step * times)
                      : null,
                ),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    label: '$label ${format(value)} $unit',
                    excludeSemantics: true,
                    child: AmountText(
                      '${format(value)} $unit',
                      color: valueColor,
                    ),
                  ),
                ),
                _StepButton(
                  icon: Icons.add_rounded,
                  label: increaseLabel,
                  onStep: value < max ? (times) => _change(step * times) : null,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StepButton extends StatefulWidget {
  const _StepButton({
    required this.icon,
    required this.label,
    required this.onStep,
  });

  final IconData icon;
  final String label;

  /// Moves by the given number of steps. Null at the limit.
  final ValueChanged<int>? onStep;

  @override
  State<_StepButton> createState() => _StepButtonState();
}

class _StepButtonState extends State<_StepButton> {
  Timer? _timer;

  void _startRepeating() {
    if (widget.onStep == null) return;
    var ticks = 0;
    widget.onStep!(1);
    _timer = Timer.periodic(const Duration(milliseconds: 120), (_) {
      final onStep = widget.onStep;
      if (onStep == null) return _stopRepeating();
      ticks++;
      onStep(ticks < 8 ? 1 : (ticks < 20 ? 5 : 10));
    });
  }

  void _stopRepeating() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stopRepeating();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final onStep = widget.onStep;
    return GestureDetector(
      excludeFromSemantics: true,
      onLongPressStart: (_) => _startRepeating(),
      onLongPressEnd: (_) => _stopRepeating(),
      onLongPressCancel: _stopRepeating,
      child: IconButton.filled(
        onPressed: onStep == null ? null : () => onStep(1),
        icon: Icon(widget.icon, size: 24, semanticLabel: widget.label),
        style: IconButton.styleFrom(
          backgroundColor: KisanColors.tintStrong,
          foregroundColor: KisanColors.ink,
          disabledBackgroundColor: KisanColors.limestone,
          disabledForegroundColor: KisanColors.lineStrong,
          fixedSize: const Size.square(TapSize.min),
          shape: const RoundedRectangleBorder(borderRadius: Corner.tile),
        ),
      ),
    );
  }
}
