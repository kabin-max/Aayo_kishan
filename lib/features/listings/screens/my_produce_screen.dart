import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/format/numbers.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/l10n.dart';
import '../../profile/widgets/confirm_dialog.dart';
import '../data/listing.dart';
import '../data/post_queue.dart';
import '../state/my_listings_controller.dart';
import '../state/post_queue_controller.dart';
import '../state/produce_types.dart';
import '../widgets/farmer_listing_card.dart';
import '../widgets/farmer_parts.dart';
import '../widgets/farmer_queue_card.dart';

class MyProduceScreen extends ConsumerStatefulWidget {
  const MyProduceScreen({super.key});

  @override
  ConsumerState<MyProduceScreen> createState() => _MyProduceScreenState();
}

class _MyProduceScreenState extends ConsumerState<MyProduceScreen> {
  final _closing = <String>{};
  StreamSubscription<String>? _posted;

  @override
  void initState() {
    super.initState();
    _posted = ref.read(postQueueProvider).posted.listen((_) {
      if (mounted) showNote(context, context.l10n.listingPosted);
    });
  }

  @override
  void dispose() {
    unawaited(_posted?.cancel());
    super.dispose();
  }

  void _add() => unawaited(context.push(Routes.addProduce));

  Future<void> _refresh() =>
      refreshOrTell(context, ref.read(myListingsProvider.notifier).refresh);

  Future<void> _close(MyListing listing) async {
    final l10n = context.l10n;
    final agreed = await confirm(
      context,
      title: listing.name(nepali: l10n.isNepali),
      body: l10n.closeListingConfirm,
      action: l10n.closeListing,
      kind: KisanButtonKind.destructive,
    );
    if (!agreed || !mounted) return;
    setState(() => _closing.add(listing.id));
    try {
      await ref.read(myListingsProvider.notifier).close(listing.id);
      // Until the new list is here, the old one still says "On sale".
      if (mounted) await ref.read(myListingsProvider.future);
    } on ApiException catch (error) {
      if (mounted) showNote(context, context.l10n.error(error.code));
    } finally {
      if (mounted) setState(() => _closing.remove(listing.id));
    }
  }

  Future<void> _discard(QueuedListing entry) async {
    final l10n = context.l10n;
    final agreed = await confirm(
      context,
      title: l10n.queueDiscard,
      body: l10n.queueDiscardConfirm,
      action: l10n.queueDiscard,
      kind: KisanButtonKind.destructive,
    );
    if (!agreed || !mounted) return;
    final removed = await ref
        .read(postQueueStateProvider.notifier)
        .discard(entry.id);
    if (!removed && mounted) showNote(context, context.l10n.queueSending);
  }

  void _retry(QueuedListing entry) {
    final queue = ref.read(postQueueStateProvider.notifier);
    unawaited(entry.failure == null ? queue.sendNow() : queue.retry(entry.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final listings = ref.watch(myListingsProvider);
    final queue = ref.watch(postQueueStateProvider);
    final page = listings.value;
    final now = ref.watch(clockProvider)();
    final onSale = [
      for (final item in page?.items ?? const <MyListing>[])
        if (item.status == ListingStatus.active && !item.isPast(now)) item,
    ];
    final add = KisanButton(
      label: l10n.actionAdd,
      icon: Icons.add_rounded,
      onPressed: _add,
    );
    // Beside large text the button would break the title into pieces.
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 12;
    final isEmpty =
        page != null &&
        page.items.isEmpty &&
        !page.hasMore &&
        queue.entries.isEmpty;

    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KisanHeader(
            title: l10n.myProduceTitle,
            // With more pages to come, the number would be too low.
            subtitle: onSale.isEmpty || page!.hasMore
                ? null
                : l10n.onSaleCount(
                    formatNumber(onSale.length, nepali: l10n.isNepali),
                  ),
            trailing: isLarge || isEmpty ? null : add,
            bottom: isLarge && !isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                    child: add,
                  )
                : null,
          ),
          const OfflineBanner(),
          Expanded(
            child: isEmpty
                ? StateMessage(
                    icon: Icons.inventory_2_outlined,
                    title: l10n.myProduceEmpty,
                    body: l10n.myProduceEmptyBody,
                    actionLabel: l10n.addProduce,
                    onAction: _add,
                  )
                : RefreshIndicator(
                    onRefresh: _refresh,
                    child: _list(listings, page, queue, onSale, now),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _list(
    AsyncValue<Paged<MyListing>> listings,
    Paged<MyListing>? page,
    PostQueueState queue,
    List<MyListing> onSale,
    DateTime now,
  ) {
    final l10n = context.l10n;
    final names = {
      for (final type in ref.watch(produceTypesProvider).value ?? const [])
        type.id: type.name(nepali: l10n.isNepali),
    };
    final past = [
      for (final item in page?.items ?? const <MyListing>[])
        if (!onSale.contains(item)) item,
    ];
    final cards = <Widget>[
      for (final entry in queue.entries)
        FarmerQueueCard(
          key: ValueKey(entry.id),
          entry: entry,
          name: names[entry.listing.produceTypeId],
          sending: queue.sendingId == entry.id,
          onRetry: () => _retry(entry),
          onDiscard: () => _discard(entry),
        ),
      for (final listing in onSale)
        FarmerListingCard(
          key: ValueKey(listing.id),
          listing: listing,
          now: now,
          closing: _closing.contains(listing.id),
          onClose: () => _close(listing),
          onOpenRequests: () => context.go(Routes.requests),
        ),
      if (past.isNotEmpty) SectionTitle(l10n.myProducePast),
      for (final listing in past)
        FarmerPastListingCard(
          key: ValueKey(listing.id),
          listing: listing,
          now: now,
        ),
      if (page != null && page.hasMore)
        NextPage(
          key: ValueKey(page.nextCursor),
          page: page,
          onLoad: ref.read(myListingsProvider.notifier).loadMore,
        )
      else if (page == null)
        if (listings.hasError && !listings.isLoading)
          StateMessage(
            icon: Icons.cloud_off_rounded,
            title: l10n.loadFailed,
            body: l10n.errorFrom(listings.error!),
            actionLabel: l10n.actionRetry,
            onAction: () => ref.invalidate(myListingsProvider),
          )
        else
          const CardSkeletons(height: 280),
    ];
    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(Gap.lg),
      itemCount: cards.length,
      itemBuilder: (context, index) => cards[index],
      separatorBuilder: (context, index) => const SizedBox(height: Gap.lg),
    );
  }
}
