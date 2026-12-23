import 'package:material_ui/material_ui.dart';

import '../../../core/format/numbers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/price_badge.dart';
import '../../../core/widgets/produce_photo.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../data/listing.dart';
import 'farmer_parts.dart';

/// One of the farmer's listings that buyers can see.
class FarmerListingCard extends StatelessWidget {
  const FarmerListingCard({
    super.key,
    required this.listing,
    required this.now,
    required this.closing,
    required this.onClose,
    required this.onOpenRequests,
  });

  final MyListing listing;
  final DateTime now;

  /// While the server is asked to stop selling.
  final bool closing;
  final VoidCallback onClose;
  final VoidCallback onOpenRequests;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final name = listing.name(nepali: l10n.isNepali);
    final stop = KisanButton(
      label: l10n.closeListing,
      kind: KisanButtonKind.secondary,
      busy: closing,
      onPressed: onClose,
    );
    return KisanCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 176,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ProducePhoto(url: listing.photoUrl, label: name),
                Positioned(
                  top: Gap.md,
                  left: Gap.md,
                  right: Gap.md,
                  child: Align(
                    alignment: Alignment.topRight,
                    child: StatusPill(
                      label: l10n.listingStatus(listing.status),
                      tone: StatusTone.good,
                    ),
                  ),
                ),
                Positioned(
                  bottom: Gap.md,
                  left: Gap.md,
                  right: Gap.md,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: PriceBadge(price: _price(l10n, listing)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(name, style: text.titleLarge),
                const SizedBox(height: Gap.xs),
                Text(
                  '${_left(l10n, listing)} · '
                  '${untilDay(context, listing.availableUntil, now)}',
                  style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
                ),
                const SizedBox(height: Gap.lg),
                if (listing.pendingRequests > 0)
                  KisanButtonPair(
                    secondary: stop,
                    primary: KisanButton(
                      label: l10n.pendingRequests(
                        formatNumber(
                          listing.pendingRequests,
                          nepali: l10n.isNepali,
                        ),
                      ),
                      kind: KisanButtonKind.secondary,
                      onPressed: onOpenRequests,
                    ),
                  )
                else
                  stop,
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A listing buyers can no longer see: sold out, closed, past its last day or
/// removed by the Kisan team. Small and quiet, with nothing to tap.
class FarmerPastListingCard extends StatelessWidget {
  const FarmerPastListingCard({
    super.key,
    required this.listing,
    required this.now,
  });

  final MyListing listing;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final name = listing.name(nepali: l10n.isNepali);
    final isPast =
        listing.status == ListingStatus.active && listing.isPast(now);
    return KisanCard(
      padding: const EdgeInsets.all(Gap.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gap.md,
        children: [
          ClipRRect(
            borderRadius: Corner.tile,
            child: SizedBox.square(
              dimension: 64,
              child: ProducePhoto(url: listing.photoUrl, label: name),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.xs,
              children: [
                Text(
                  name,
                  style: text.titleLarge!.copyWith(color: KisanColors.inkSoft),
                ),
                Text(
                  '${_price(l10n, listing)} · ${_left(l10n, listing)}',
                  style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
                ),
                StatusPill(
                  label: isPast
                      ? l10n.listingPast
                      : l10n.listingStatus(listing.status),
                  tone: listing.status == ListingStatus.hidden
                      ? StatusTone.bad
                      : StatusTone.neutral,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _price(AppLocalizations l10n, MyListing listing) =>
    '${formatRupees(listing.pricePerKg, nepali: l10n.isNepali)} / ${l10n.unitKg}';

String _left(AppLocalizations l10n, MyListing listing) => l10n.remainingKg(
  formatNumber(listing.quantityRemainingKg, nepali: l10n.isNepali),
);
