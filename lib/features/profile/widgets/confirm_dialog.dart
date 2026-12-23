import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';

/// Asks before something that cannot be undone. True when the user agrees.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  String? body,
  required String action,
  required KisanButtonKind kind,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        insetPadding: const EdgeInsets.all(Gap.lg),
        contentPadding: const EdgeInsets.all(Gap.lg),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.md,
          children: [
            Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
            if (body != null)
              Text(body, style: Theme.of(context).textTheme.bodyLarge),
            // Stacked, because half a dialog is too narrow for these labels.
            KisanButton(
              kind: kind,
              label: action,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            KisanButton(
              kind: KisanButtonKind.secondary,
              label: context.l10n.actionBack,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    ) ??
    false;
