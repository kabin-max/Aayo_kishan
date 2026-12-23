import 'package:material_ui/material_ui.dart';

import '../../../core/limits.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import 'buyer_format.dart';

/// Lets the buyer type an exact quantity, such as 2.5 kg. Null when closed.
Future<double?> showQuantitySheet(
  BuildContext context, {
  required double current,
  required double max,
}) => showModalBottomSheet<double>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _QuantitySheet(current: current, max: max),
);

/// Reads kilograms typed with Latin or Nepali digits. Null if it is no amount.
double? parseQuantity(String text) {
  final latin = text.trim().replaceAllMapped(
    RegExp('[०-९]'),
    (m) => '${m[0]!.codeUnitAt(0) - '०'.codeUnitAt(0)}',
  );
  // Grouping such as 1,000. "2,5" is unclear, so it is refused.
  if (!RegExp(r'^(\d+|\d{1,2}(,\d{2})*,\d{3})?(\.\d+)?$').hasMatch(latin)) {
    return null;
  }
  final value = double.tryParse(latin.replaceAll(',', ''));
  return value != null && Limits.isAmount(value) ? value : null;
}

class _QuantitySheet extends StatefulWidget {
  const _QuantitySheet({required this.current, required this.max});

  final double current;
  final double max;

  @override
  State<_QuantitySheet> createState() => _QuantitySheetState();
}

class _QuantitySheetState extends State<_QuantitySheet> {
  final _text = TextEditingController();
  String? _error;
  bool _filled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_filled) return;
    _filled = true;
    _text.text = context.l10n.number(widget.current);
    _text.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _text.text.length,
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final l10n = context.l10n;
    final value = parseQuantity(_text.text);
    if (value != null && value <= widget.max) {
      Navigator.pop(context, value);
      return;
    }
    setState(
      () => _error = value == null
          ? l10n.draftQuantityInvalid
          : l10n.quantityTooHigh(l10n.number(widget.max)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Gap.lg,
        Gap.lg,
        Gap.lg,
        Gap.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.lg,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.quantityLabel, style: text.headlineSmall),
            ),
            Semantics(
              label: l10n.quantityLabel,
              child: TextField(
                controller: _text,
                autofocus: true,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _save(),
                style: NumberStyle.large,
                decoration: InputDecoration(
                  suffixText: l10n.unitKg,
                  suffixStyle: text.bodyLarge,
                  errorText: _error,
                ),
              ),
            ),
            KisanButton(label: l10n.actionSave, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
