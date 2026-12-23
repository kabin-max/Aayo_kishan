import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/numbers.dart';
import '../../../core/limits.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';

/// Types one exact number. Returns it, or null when closed.
class FarmerAmountSheet extends StatefulWidget {
  const FarmerAmountSheet({
    super.key,
    required this.title,
    required this.unit,
    required this.value,
    required this.missing,
  });

  final String title;
  final String unit;
  final double? value;
  final String missing;

  @override
  State<FarmerAmountSheet> createState() => _FarmerAmountSheetState();
}

class _FarmerAmountSheetState extends State<FarmerAmountSheet> {
  final _text = TextEditingController();
  bool _filled = false;
  String? _problem;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final value = widget.value;
    if (_filled || value == null) return;
    _filled = true;
    final text = formatNumber(
      value,
      nepali: context.l10n.isNepali,
    ).replaceAll(',', '');
    // Selected, so typing replaces it.
    _text.value = TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: 0, extentOffset: text.length),
    );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final value = double.tryParse(toLatinDigits(_text.text)) ?? 0;
    if (Limits.isAmount(value)) return Navigator.pop(context, value);
    setState(
      () => _problem = value > Limits.maxAmount
          ? context.l10n.amountTooHigh
          : widget.missing,
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        Gap.lg,
        Gap.xl,
        Gap.lg,
        Gap.lg + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.lg,
        children: [
          Semantics(
            header: true,
            child: Text(
              widget.title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          Semantics(
            label: widget.title,
            child: TextField(
              controller: _text,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              textInputAction: TextInputAction.done,
              textAlign: TextAlign.center,
              style: NumberStyle.large,
              inputFormatters: [
                AmountInputFormatter(nepali: context.l10n.isNepali),
              ],
              decoration: InputDecoration(
                suffixText: widget.unit,
                errorText: _problem,
              ),
              onSubmitted: (_) => _save(),
            ),
          ),
          KisanButton(label: context.l10n.actionSave, onPressed: _save),
        ],
      ),
    ),
  );
}

/// Nepali keyboards may type Devanagari digits. Returns 0 to 9 for them.
String toLatinDigits(String text) => text.replaceAllMapped(
  RegExp('[०-९]'),
  (m) => '${m[0]!.codeUnitAt(0) - 0x0966}',
);

/// Lets in digits of both kinds with at most two decimals, and shows them in
/// the user's digits.
class AmountInputFormatter extends TextInputFormatter {
  AmountInputFormatter({required this.nepali});

  final bool nepali;
  static final _amount = RegExp(r'^\d{0,7}(\.\d{0,2})?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Some keyboards offer only a comma for decimals.
    final latin = toLatinDigits(newValue.text).replaceAll(',', '.');
    if (!_amount.hasMatch(latin)) return oldValue;
    return newValue.copyWith(text: nepali ? toDevanagariDigits(latin) : latin);
  }
}
