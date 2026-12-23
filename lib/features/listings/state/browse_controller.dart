import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/providers.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/storage/local_store.dart';
import '../../auth/state/session_controller.dart';
import '../data/listing.dart';
import '../data/listings_repository.dart';
import 'browse_filters.dart';

final browseProvider = AsyncNotifierProvider<BrowseController, Paged<Listing>>(
  BrowseController.new,
  retry: noRetry,
);

/// The feed. Without internet it shows the last plain feed, filtered here.
class BrowseController extends PagedController<Listing> {
  static const _file = '${StorePrefix.cache}feed.json';

  @override
  Future<Paged<Listing>> build() {
    ref.watch(userIdProvider);
    ref.watch(browseFiltersProvider);
    return start();
  }

  @override
  Object idOf(Listing item) => item.id;

  @override
  Future<Page<Listing>> fetch(String? cursor) => ref
      .read(listingsRepositoryProvider)
      .browse(ref.read(browseFiltersProvider), cursor: cursor);

  @override
  Future<Paged<Listing>> loadFirst() async {
    final filters = ref.read(browseFiltersProvider);
    final store = ref.read(localStoreProvider);
    final now = ref.read(clockProvider);
    try {
      final first = await super.loadFirst();
      if (filters.isPlain) unawaited(_save(store, first.items, now()));
      return first;
    } on ApiException catch (error) {
      final saved = error.isRetryable
          ? await _load(store, filters, now())
          : null;
      if (saved == null) rethrow;
      return saved;
    }
  }

  Future<void> _save(LocalStore store, List<Listing> items, DateTime at) async {
    try {
      await store.writeJson(_file, {
        'savedAt': at.toUtc().toIso8601String(),
        'items': [for (final item in items) item.toJson()],
      });
    } on Exception {
      // A full phone only loses the offline copy.
    }
  }

  Future<Paged<Listing>?> _load(
    LocalStore store,
    BrowseFilters filters,
    DateTime now,
  ) async {
    final saved = await store.readJson(_file);
    if (saved == null) return null;
    return Paged([
      for (final item in Page.fromJson(saved, Listing.fromJson).items)
        if (filters.matches(item) && item.isAvailable(now)) item,
    ], cachedAt: asTime(saved['savedAt']).toLocal());
  }
}
