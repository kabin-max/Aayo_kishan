import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/l10n.dart';
import '../../orders/data/order.dart';
import '../../orders/state/order_actions.dart';
import '../data/listing.dart';
import '../state/listing_detail_controller.dart';
import '../widgets/buyer_listing_body.dart';
import '../widgets/report_sheet.dart';

/// One listing, where the buyer chooses how much and asks to buy.
class ListingDetailScreen extends ConsumerStatefulWidget {
  const ListingDetailScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<ListingDetailScreen> createState() =>
      _ListingDetailScreenState();
}

class _ListingDetailScreenState extends ConsumerState<ListingDetailScreen> {
  double _quantityKg = 1;
  bool _sending = false;

  void _back() => context.canPop() ? context.pop() : context.go(Routes.browse);

  Future<void> _request(Listing listing, double quantityKg) async {
    final l10n = context.l10n;
    // Also tells the buyer who has already left this screen.
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    setState(() => _sending = true);
    try {
      final order = await ref
          .read(orderActionsProvider.notifier)
          .request(listing, quantityKg);
      // An earlier request whose answer was lost may come back instead.
      final isThisOne =
          order.quantityKg == quantityKg &&
          order.status == OrderStatus.requested;
      messenger.showSnackBar(
        SnackBar(
          content: Text(isThisOne ? l10n.requestSent : l10n.requestEarlier),
        ),
      );
      if (mounted) context.pushReplacement(Routes.order(order.id));
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.errorFrom(error))));
      if (!mounted) return;
      setState(() => _sending = false);
      if (const {
        ErrorCode.insufficientStock,
        ErrorCode.listingUnavailable,
        ErrorCode.notFound,
      }.contains(error.code)) {
        ref.invalidate(listingDetailProvider(widget.id));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final detail = ref.watch(listingDetailProvider(widget.id));
    final preview = ref.watch(listingPreviewProvider(widget.id));
    final now = ref.watch(clockProvider)();

    final error = detail.isLoading ? null : detail.error;
    final isGone = error is ApiException && error.code == ErrorCode.notFound;
    final listing = isGone
        ? null
        : detail.value ?? (error == null ? preview : null);
    // The farmer may have sold some while this was open.
    final quantityKg = listing == null
        ? _quantityKg
        : min(_quantityKg, listing.quantityRemainingKg);

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KisanHeader(
            title: listing?.name(nepali: l10n.isNepali) ?? l10n.browseTitle,
            onBack: _back,
            backLabel: l10n.actionBack,
            trailing: listing == null
                ? null
                : KisanIconButton(
                    icon: Icons.flag_outlined,
                    label: l10n.report,
                    onPressed: () => showReportSheet(
                      context,
                      target: ReportTarget.listing,
                      targetId: listing.id,
                    ),
                  ),
          ),
          const OfflineBanner(),
          Expanded(
            child: listing != null
                ? BuyerListingBody(
                    listing: listing,
                    now: now,
                    quantityKg: quantityKg,
                    onQuantity: _sending
                        ? null
                        : (value) => setState(() => _quantityKg = value),
                  )
                : isGone
                ? StateMessage(
                    icon: Icons.remove_shopping_cart_outlined,
                    title: l10n.listingGone,
                    body: l10n.listingGoneBody,
                    actionLabel: l10n.goToBrowse,
                    onAction: () => context.go(Routes.browse),
                  )
                : error != null
                ? StateMessage(
                    icon: Icons.cloud_off_rounded,
                    title: l10n.loadFailed,
                    body: l10n.errorFrom(error),
                    actionLabel: l10n.actionRetry,
                    onAction: () =>
                        ref.invalidate(listingDetailProvider(widget.id)),
                  )
                : const _Loading(),
          ),
          if (listing != null)
            _BottomBar(
              child: listing.isAvailable(now)
                  ? KisanButton(
                      label: l10n.requestToBuy,
                      busy: _sending,
                      onPressed: () => _request(listing, quantityKg),
                    )
                  : KisanButton(
                      label: l10n.goToBrowse,
                      onPressed: () => context.go(Routes.browse),
                    ),
            ),
        ],
      ),
    );
  }
}

/// Keeps the main action in reach while the rest scrolls.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: KisanColors.limestone,
      border: Border(top: kisanBorder),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Gap.lg,
          vertical: Gap.md,
        ),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.loading,
    liveRegion: true,
    child: ListView(
      padding: const EdgeInsets.all(Gap.lg),
      children: const [
        Skeleton(height: 224, radius: 16),
        SizedBox(height: Gap.lg),
        Align(
          alignment: Alignment.centerLeft,
          child: Skeleton(width: 180, height: 32),
        ),
        SizedBox(height: Gap.lg),
        Skeleton(height: 112, radius: 16),
        SizedBox(height: Gap.xl),
        Skeleton(height: 60, radius: 12),
      ],
    ),
  );
}
