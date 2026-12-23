import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/l10n.dart';
import '../data/listing.dart';
import '../data/listings_repository.dart';
import '../state/browse_controller.dart';
import '../state/browse_filters.dart';
import '../widgets/buyer_browse_header.dart';
import '../widgets/buyer_format.dart';
import '../widgets/buyer_listing_card.dart';
import '../widgets/buyer_load_more.dart';

/// The buyer's feed of fresh produce.
class BrowseScreen extends ConsumerStatefulWidget {
  const BrowseScreen({super.key});

  @override
  ConsumerState<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends ConsumerState<BrowseScreen> {
  late final _search = TextEditingController(
    text: ref.read(browseFiltersProvider).query,
  );

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _reload({bool quiet = false}) async {
    try {
      if (ref.read(browseProvider).hasError) {
        // Starting over also drops what an earlier filter had found.
        ref.invalidate(browseProvider);
        await ref.read(browseProvider.future);
      } else {
        await ref.read(browseProvider.notifier).refresh();
      }
    } on ApiException catch (error) {
      if (quiet || !mounted || ref.read(browseProvider).hasError) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.errorFrom(error))));
    }
  }

  void _showAll() {
    _search.clear();
    ref.invalidate(browseFiltersProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(isOnlineProvider, (before, now) {
      final feed = ref.read(browseProvider);
      final isBack = before?.value == false && now.value == true;
      if (isBack && (feed.hasError || feed.value?.cachedAt != null)) {
        _reload(quiet: true);
      }
    });
    final feed = ref.watch(browseProvider);
    // On a small screen or with large text the header would leave too little
    // room, so there it scrolls away with the feed.
    final fixedHeader =
        !hasLargeText(context) && MediaQuery.sizeOf(context).height >= 600;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BuyerBrowseHeader(search: _search),
        _offlineBanner(feed.isLoading ? null : feed.value?.cachedAt),
      ],
    );
    final list = RefreshIndicator(
      color: KisanColors.sindoor,
      onRefresh: _reload,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          if (!fixedHeader) SliverToBoxAdapter(child: header),
          _content(feed),
        ],
      ),
    );
    return Scaffold(
      body: fixedHeader
          ? Column(
              children: [
                header,
                Expanded(child: list),
              ],
            )
          : list,
    );
  }

  Widget _offlineBanner(DateTime? savedAt) {
    if (savedAt == null) return const OfflineBanner();
    final l10n = context.l10n;
    final now = ref.read(clockProvider)();
    final online = ref.watch(isOnlineProvider).value ?? true;
    final time = l10n.savedTime(savedAt, now);
    // A server problem or a slow connection also brings up the saved list.
    return OfflineBanner(
      message: online ? l10n.savedCached(time) : l10n.offlineCached(time),
    );
  }

  Widget _content(AsyncValue<Paged<Listing>> feed) {
    final l10n = context.l10n;
    // A new search or filter also counts as loading, because the old results
    // would not match it.
    if (feed.isLoading) {
      return SliverPadding(
        padding: const EdgeInsets.all(Gap.lg),
        sliver: SliverToBoxAdapter(
          child: Semantics(
            label: l10n.loading,
            liveRegion: true,
            child: const Column(
              spacing: Gap.lg,
              children: [BuyerListingSkeleton(), BuyerListingSkeleton()],
            ),
          ),
        ),
      );
    }
    if (feed.error case final error?) {
      return _message(
        StateMessage(
          icon: Icons.cloud_off_rounded,
          title: l10n.loadFailed,
          body: l10n.errorFrom(error),
          actionLabel: l10n.actionRetry,
          onAction: _reload,
        ),
      );
    }
    final page = feed.requireValue;
    if (page.items.isEmpty && !page.hasMore) {
      return _message(_empty(ref.read(browseFiltersProvider)));
    }
    return SliverPadding(
      padding: const EdgeInsets.all(Gap.lg),
      sliver: SliverList.separated(
        itemCount: page.items.length + 1,
        separatorBuilder: (_, _) => const SizedBox(height: Gap.lg),
        itemBuilder: (context, index) {
          if (index == page.items.length) {
            return BuyerLoadMore(
              page: page,
              onLoad: ref.read(browseProvider.notifier).loadMore,
            );
          }
          final listing = page.items[index];
          return BuyerListingCard(
            key: ValueKey(listing.id),
            listing: listing,
            onTap: () => context.push(Routes.listing(listing.id)),
          );
        },
      ),
    );
  }

  Widget _message(Widget message) =>
      SliverFillRemaining(hasScrollBody: false, child: message);

  Widget _empty(BrowseFilters filters) {
    final l10n = context.l10n;
    if (filters == const BrowseFilters()) {
      return StateMessage(
        icon: Icons.storefront_outlined,
        title: l10n.browseEmpty,
        body: l10n.browseEmptyBody,
        actionLabel: l10n.actionRefresh,
        onAction: _reload,
      );
    }
    // The title repeats what was looked for.
    final wanted = [
      if (filters.query.isNotEmpty) filters.query,
      if (filters.category != null) l10n.category(filters.category),
      if (filters.radiusKm case final km?) l10n.withinKm(l10n.number(km)),
    ];
    return StateMessage(
      icon: Icons.search_off_rounded,
      title: wanted.join(' · '),
      body: l10n.browseNoMatch,
      actionLabel: l10n.browseShowAll,
      onAction: _showAll,
    );
  }
}
