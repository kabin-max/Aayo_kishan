import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';

/// The top of a screen: a large title on tabs, or a Back button and a smaller
/// title on screens opened from another one. It grows with the text size, so
/// put it first in a [Column] and not in `Scaffold.appBar`.
class KisanHeader extends StatelessWidget {
  const KisanHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.onBack,
    this.backLabel,
    this.trailing,
    this.bottom,
  }) : assert(onBack == null || backLabel != null);

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final String? backLabel;
  final Widget? trailing;

  /// Search and filters, under the title.
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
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
                child: Row(
                  spacing: Gap.md,
                  children: [
                    if (onBack != null)
                      KisanIconButton(
                        icon: Icons.arrow_back_rounded,
                        label: backLabel!,
                        onPressed: onBack,
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Semantics(
                            header: true,
                            child: Text(
                              title,
                              style: onBack == null
                                  ? text.headlineMedium
                                  : text.headlineSmall,
                            ),
                          ),
                          if (subtitle != null)
                            Text(
                              subtitle!,
                              style: text.bodySmall!.copyWith(
                                color: KisanColors.inkSoft,
                              ),
                            ),
                        ],
                      ),
                    ),
                    ?trailing,
                  ],
                ),
              ),
              ?bottom,
            ],
          ),
        ),
      ),
    );
  }
}

/// A square button with only an icon. [label] is read aloud.
class KisanIconButton extends StatelessWidget {
  const KisanIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    icon: Icon(icon, size: 24, semanticLabel: label),
    style: IconButton.styleFrom(
      backgroundColor: KisanColors.card,
      foregroundColor: KisanColors.ink,
      fixedSize: const Size.square(TapSize.min),
      side: kisanBorder,
      shape: const RoundedRectangleBorder(borderRadius: Corner.control),
    ),
  );
}
