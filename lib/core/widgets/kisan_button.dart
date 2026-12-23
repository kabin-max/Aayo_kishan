import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

enum KisanButtonKind {
  /// The one main action on a screen.
  primary,

  /// Everything else.
  secondary,

  /// Finishes a deal: "Mark done".
  success,

  /// Signs out, hides or cancels something.
  destructive,
}

class KisanButton extends StatelessWidget {
  const KisanButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.kind = KisanButtonKind.primary,
    this.busy = false,
    this.busyLabel,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final KisanButtonKind kind;

  /// Shows progress and ignores taps, so a double tap cannot send twice.
  final bool busy;

  /// Replaces [label] while busy, for example "Sending".
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (kind) {
      KisanButtonKind.primary => (KisanColors.sindoor, KisanColors.onSindoor),
      KisanButtonKind.secondary => (KisanColors.card, KisanColors.ink),
      KisanButtonKind.success => (KisanColors.success, KisanColors.onSindoor),
      KisanButtonKind.destructive => (KisanColors.card, KisanColors.error),
    };
    final enabled = onPressed != null && !busy;
    final outlined =
        kind == KisanButtonKind.secondary ||
        kind == KisanButtonKind.destructive;

    return FilledButton(
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor: busy ? background : KisanColors.tintStrong,
        disabledForegroundColor: busy ? foreground : KisanColors.inkSoft,
        minimumSize: const Size(TapSize.min, TapSize.button),
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.lg,
          vertical: Gap.sm,
        ),
        textStyle: Theme.of(context).textTheme.labelLarge,
        side: outlined ? kisanBorder : null,
        shape: const RoundedRectangleBorder(borderRadius: Corner.control),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (busy)
            SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(
                strokeWidth: 3,
                color: foreground,
              ),
            )
          else if (icon != null)
            Icon(icon, size: 20),
          if (busy || icon != null) const SizedBox(width: Gap.sm),
          Flexible(
            child: Text(
              busy ? busyLabel ?? label : label,
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// Two buttons side by side, stacked with the main one on top when large text
/// would break words inside half-width buttons.
class KisanButtonPair extends StatelessWidget {
  const KisanButtonPair({
    super.key,
    required this.secondary,
    required this.primary,
  });

  final KisanButton secondary;
  final KisanButton primary;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(10) > 12) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [primary, secondary],
      );
    }
    return Row(
      spacing: Gap.md,
      children: [
        Expanded(child: secondary),
        Expanded(child: primary),
      ],
    );
  }
}
