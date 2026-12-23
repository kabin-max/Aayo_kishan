import 'package:material_ui/material_ui.dart';

import '../theme/kisan_colors.dart';
import '../theme/kisan_theme.dart';
import 'kisan_button.dart';

/// Fills a screen that is empty, offline or failed. [body] says what to do.
class StateMessage extends StatelessWidget {
  const StateMessage({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(Gap.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: KisanColors.sindoor),
            const SizedBox(height: Gap.lg),
            Text(title, textAlign: TextAlign.center, style: text.headlineSmall),
            const SizedBox(height: Gap.sm),
            Text(body, textAlign: TextAlign.center, style: text.bodyMedium),
            if (actionLabel != null) ...[
              const SizedBox(height: Gap.xl),
              KisanButton(label: actionLabel!, onPressed: onAction),
            ],
          ],
        ),
      ),
    );
  }
}
