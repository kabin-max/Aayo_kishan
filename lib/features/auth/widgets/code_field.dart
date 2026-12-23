import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/phone_number.dart';

/// Six boxes for the code from the SMS. One invisible field lies over them, so
/// typing, pasting and filling in from the SMS all work as in any field.
class CodeField extends StatefulWidget {
  const CodeField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.enabled = true,
  });

  static const length = 6;

  final TextEditingController controller;
  final VoidCallback onSubmitted;
  final bool enabled;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Gap.sm,
    children: [
      ExcludeSemantics(
        child: Text(
          context.l10n.codeLabel,
          style: Theme.of(context).textTheme.labelMedium,
        ),
      ),
      Stack(
        children: [
          ExcludeSemantics(
            child: ListenableBuilder(
              listenable: Listenable.merge([widget.controller, _focus]),
              builder: (context, _) => _boxes(widget.controller.text),
            ),
          ),
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              alwaysIncludeSemantics: true,
              child: Semantics(
                label: context.l10n.codeLabel,
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  autofocus: true,
                  showCursor: false,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  inputFormatters: const [_CodeFormatter()],
                  // The invisible text must not outgrow the boxes.
                  style: const TextStyle(fontSize: 16),
                  onSubmitted: (_) => widget.onSubmitted(),
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _boxes(String code) => Row(
    spacing: Gap.sm,
    children: [
      for (var i = 0; i < CodeField.length; i++)
        Expanded(
          child: AnimatedContainer(
            duration: Motion.fast,
            height: TapSize.button,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: KisanColors.card,
              borderRadius: Corner.control,
              border: i < code.length || (_focus.hasFocus && i == code.length)
                  ? const Border.fromBorderSide(kisanSelectedBorder)
                  : Border.all(color: KisanColors.lineStrong, width: 1.5),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                i < code.length ? code[i] : '',
                style: NumberStyle.large,
              ),
            ),
          ),
        ),
    ],
  );
}

/// Keeps the first six digits, also from a pasted message or in Nepali digits.
class _CodeFormatter extends TextInputFormatter {
  const _CodeFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = toAsciiDigits(newValue.text)
        .replaceAll(RegExp('[^0-9]'), '');
    final code = digits.length > CodeField.length
        ? digits.substring(0, CodeField.length)
        : digits;
    if (code == newValue.text) return newValue;
    return TextEditingValue(
      text: code,
      selection: TextSelection.collapsed(offset: code.length),
    );
  }
}
