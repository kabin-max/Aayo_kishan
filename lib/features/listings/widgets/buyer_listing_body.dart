import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/number_stepper.dart';
import '../../../core/widgets/price_badge.dart';
import '../../../l10n/l10n.dart';
import '../data/listing.dart';
import 'buyer_format.dart';
import 'buyer_listing_card.dart';
import 'buyer_photo.dart';
import 'buyer_quantity_sheet.dart';

/// Everything on the listing detail screen between its title and its button.
class BuyerListingBody extends StatelessWidget {
  const BuyerListingBody({
    super.key,
    required this.listing,
    required this.now,
    required this.quantityKg,
    required this.onQuantity,
  });

  final Listing listing;
  final DateTime now;
  final double quantityKg;

  /// Null while a request is on its way.
  final ValueChanged<double>? onQuantity;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: [
        _photo(l10n),
        const SizedBox(height: Gap.lg),
        Text(
          l10n.remainingKg(l10n.number(listing.quantityRemainingKg)),
          style: text.headlineMedium,
        ),
        Text(
          l10n.untilDay(listing.availableUntil, now),
          style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
        ),
        const SizedBox(height: Gap.lg),
        _FarmerCard(listing: listing),
        const SizedBox(height: Gap.xl),
        if (listing.isAvailable(now)) ...[
          _QuantityPicker(
            quantityKg: quantityKg,
            maxKg: listing.quantityRemainingKg,
            onChanged: onQuantity,
          ),
          const SizedBox(height: Gap.lg),
          _TotalBox(total: orderTotal(quantityKg, listing.pricePerKg)),
        ] else
          _NotForSale(listing: listing, now: now),
      ],
    );
  }

  Widget _photo(AppLocalizations l10n) => Container(
    height: 224,
    clipBehavior: Clip.antiAlias,
    decoration: const BoxDecoration(borderRadius: Corner.card),
    foregroundDecoration: const BoxDecoration(
      borderRadius: Corner.card,
      border: Border.fromBorderSide(kisanBorder),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        BuyerPhoto(
          listingId: listing.id,
          url: listing.photoUrl,
          label: listing.name(nepali: l10n.isNepali),
        ),
        Positioned(
          left: Gap.md,
          right: Gap.md,
          bottom: Gap.md,
          child: Align(
            alignment: Alignment.bottomLeft,
            child: PriceBadge(
              price: l10n.priceTag(listing.pricePerKg),
              large: true,
            ),
          ),
        ),
      ],
    ),
  );
}

class _FarmerCard extends StatelessWidget {
  const _FarmerCard({required this.listing});

  final Listing listing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final soft = text.bodySmall!.copyWith(color: KisanColors.inkSoft);
    final place = [
      l10n.placeName(listing.municipality, listing.district),
      if (listing.distanceKm case final distance?)
        unbroken(l10n.distanceKm(l10n.number(distance))),
    ];
    return KisanCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gap.md,
        children: [
          InitialAvatar(name: listing.farmerName),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.xs,
              children: [
                Text(listing.farmerName, style: text.titleLarge),
                if (listing.farmerRating case final rating?)
                  BuyerRating(rating: rating, count: listing.farmerReviewCount)
                else
                  Text(l10n.noRatings, style: soft),
                Text(place.join(' · '), style: text.bodyMedium),
                Text(l10n.phoneAfterAccept, style: soft),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuantityPicker extends StatelessWidget {
  const _QuantityPicker({
    required this.quantityKg,
    required this.maxKg,
    required this.onChanged,
  });

  final double quantityKg;
  final double maxKg;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    // The stepper counts whole numbers, so it gets hundredths of a kilogram.
    final max = (maxKg * 100).round();
    return AbsorbPointer(
      absorbing: onChanged == null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          NumberStepper(
            label: l10n.howMuch,
            unit: l10n.unitKg,
            value: (quantityKg * 100).round(),
            min: min(100, max),
            max: max,
            step: 100,
            format: (hundredths) => l10n.number(hundredths / 100),
            decreaseLabel: l10n.buyLess,
            increaseLabel: l10n.buyMore,
            onChanged: (hundredths) => onChanged?.call(hundredths / 100),
          ),
          TextButton.icon(
            icon: const Icon(Icons.edit_outlined, size: 20),
            label: Text(l10n.buyTypeKg),
            style: TextButton.styleFrom(
              minimumSize: const Size.square(TapSize.min),
              padding: const EdgeInsets.symmetric(horizontal: Gap.sm),
              textStyle: Theme.of(context).textTheme.labelMedium,
            ),
            onPressed: () async {
              final typed = await showQuantitySheet(
                context,
                current: quantityKg,
                max: maxKg,
              );
              if (typed != null) onChanged?.call(typed);
            },
          ),
        ],
      ),
    );
  }
}

class _TotalBox extends StatelessWidget {
  const _TotalBox({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final labels = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gap.xs,
      children: [
        Text(l10n.totalLabel, style: text.labelLarge),
        Text(
          l10n.cashOnHandover,
          style: text.bodySmall!.copyWith(color: KisanColors.inkSoft),
        ),
      ],
    );
    final amount = AmountText(l10n.rupees(total), style: NumberStyle.total);
    return KisanCard(
      tinted: true,
      child: hasLargeText(context)
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.sm,
              children: [labels, amount],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: Gap.md,
              children: [
                Flexible(child: labels),
                Flexible(child: amount),
              ],
            ),
    );
  }
}

/// Why this listing cannot be bought any more.
class _NotForSale extends StatelessWidget {
  const _NotForSale({required this.listing, required this.now});

  final Listing listing;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    // An active listing that is unavailable is either empty or too old.
    final reason = switch (listing.status) {
      ListingStatus.active =>
        listing.quantityRemainingKg > 0
            ? l10n.listingPast
            : l10n.listingSoldOut,
      final status => l10n.listingStatus(status),
    };
    return KisanCard(
      tinted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Gap.xs,
        children: [
          Text(reason, style: text.titleLarge),
          Text(l10n.errorListingUnavailable, style: text.bodyMedium),
        ],
      ),
    );
  }
}
