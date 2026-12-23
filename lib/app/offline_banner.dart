import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/providers.dart';
import '../core/theme/kisan_colors.dart';
import '../core/theme/kisan_theme.dart';
import '../l10n/l10n.dart';

/// Says that there is no internet, and disappears when it is back. [message]
/// replaces the short text, for example with the time the list was saved.
class OfflineBanner extends ConsumerWidget {
  const OfflineBanner({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final online = ref.watch(isOnlineProvider).value ?? true;
    if (online && message == null) return const SizedBox.shrink();
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: KisanColors.warningTint,
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.lg,
          vertical: Gap.sm,
        ),
        child: Row(
          spacing: Gap.sm,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              size: 20,
              color: KisanColors.onWarningTint,
            ),
            Expanded(
              child: Text(
                message ?? context.l10n.offlineBanner,
                style: Theme.of(context).textTheme.labelSmall!
                    .copyWith(color: KisanColors.onWarningTint),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
