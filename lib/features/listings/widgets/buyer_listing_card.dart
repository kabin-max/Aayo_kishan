import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/price_badge.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';
import '../data/listing.dart';
import 'buyer_format.dart';
import 'buyer_photo.dart';

/// One listing in the feed: a large photo with the price stamped on it.
class BuyerListingCard extends StatelessWidget {
  const BuyerListingCard({
    super.key,
    required this.listing,
    required this.onTap,
  });

  final Listing listing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final name = listing.name(nepali: l10n.isNepali);
    final facts = [
      l10n.placeName(listing.municipality, listing.district),
      unbroken(l10n.remainingKg(l10n.number(listing.quantityRemainingKg))),
      if (listing.distanceKm case final distance?)
        unbroken(l10n.distanceKm(l10n.number(distance))),
    ];
    return KisanCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PhotoFrame(
            child: Stack(
              fit: StackFit.expand,
              children: [
                // The name is already read from the text below.
                ExcludeSemantics(
                  child: BuyerPhoto(
                    listingId: listing.id,
                    url: listing.photoUrl,
                    label: name,
                  ),
                ),
                Positioned(
                  left: Gap.md,
                  right: Gap.md,
                  bottom: Gap.md,
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: PriceBadge(price: l10n.priceTag(listing.pricePerKg)),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Gap.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.xs,
              children: [
                Row(
                  spacing: Gap.sm,
                  children: [
                    Expanded(child: Text(name, style: text.titleLarge)),
                    if (listing.farmerRating case final rating?)
                      BuyerRating(rating: rating),
                  ],
                ),
                Text(
                  facts.join(' · '),
                  style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A star and the farmer's average, with the number of ratings if [count] is
/// given.
class BuyerRating extends StatelessWidget {
  const BuyerRating({super.key, required this.rating, this.count});

  final double rating;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final average = l10n.rating(rating);
    return Semantics(
      label: l10n.ratingStars(average),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Gap.xs,
        children: [
          const Icon(Icons.star_rounded, size: 18, color: KisanColors.sindoor),
          Text(
            count == null
                ? average
                : l10n.farmerRating(average, l10n.number(count!)),
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

/// Keeps the photo's place before it arrives, so the feed never jumps.
class _PhotoFrame extends StatelessWidget {
  const _PhotoFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxHeight: 320),
    child: AspectRatio(aspectRatio: 358 / 320, child: child),
  );
}

/// The shape of a card while the feed loads.
class BuyerListingSkeleton extends StatelessWidget {
  const BuyerListingSkeleton({super.key});

  @override
  Widget build(BuildContext context) => const KisanCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PhotoFrame(child: Skeleton(height: double.infinity, radius: 0)),
        Padding(
          padding: EdgeInsets.all(Gap.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Gap.sm,
            children: [Skeleton(width: 140, height: 22), Skeleton(height: 18)],
          ),
        ),
      ],
    ),
  );
}
