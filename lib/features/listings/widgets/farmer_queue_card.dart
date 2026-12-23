import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/format/numbers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../data/post_queue.dart';
import 'farmer_parts.dart';
import 'produce_icon.dart';

/// A listing still on this phone: waiting, being sent, or refused.
class FarmerQueueCard extends StatelessWidget {
  const FarmerQueueCard({
    super.key,
    required this.entry,
    required this.name,
    required this.sending,
    required this.onRetry,
    required this.onDiscard,
  });

  final QueuedListing entry;

  /// Null until the vegetable names are loaded.
  final String? name;
  final bool sending;
  final VoidCallback onRetry;
  final VoidCallback onDiscard;

  /// These fail again however often they are sent.
  static const _hopeless = {
    ErrorCode.photoMissing,
    ErrorCode.photoType,
    ErrorCode.photoTooLarge,
    ErrorCode.datePassed,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final listing = entry.listing;
    final failure = sending ? null : entry.failure;
    final kg = l10n.quantityKg(
      formatNumber(listing.quantityKg, nepali: l10n.isNepali),
    );
    final price = formatRupees(listing.pricePerKg, nepali: l10n.isNepali);
    final discard = KisanButton(
      label: l10n.queueDiscard,
      kind: KisanButtonKind.secondary,
      onPressed: onDiscard,
    );
    return KisanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Gap.md,
            children: [
              ProduceIcon(
                listing.produceTypeId,
                size: 40,
                color: KisanColors.sindoor,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: Gap.xs,
                  children: [
                    if (name != null) Text(name!, style: text.titleLarge),
                    Text(
                      '$kg · $price / ${l10n.unitKg}',
                      style: text.bodyMedium!.copyWith(
                        color: KisanColors.inkSoft,
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: sending
                          ? StatusPill(
                              label: l10n.queueSending,
                              tone: StatusTone.neutral,
                            )
                          : failure != null
                          ? StatusPill(
                              label: l10n.queueFailed,
                              tone: StatusTone.bad,
                            )
                          : StatusPill(
                              label: l10n.queueWaiting,
                              tone: StatusTone.waiting,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (failure != null) ProblemText(l10n.error(failure)),
          if (!sending)
            if (_hopeless.contains(failure))
              discard
            else
              KisanButtonPair(
                secondary: discard,
                primary: KisanButton(
                  label: l10n.actionRetry,
                  kind: KisanButtonKind.secondary,
                  onPressed: onRetry,
                ),
              ),
        ],
      ),
    );
  }
}
