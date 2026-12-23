import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_exception.dart';
import '../api/json.dart';

/// Turns off Riverpod's automatic retry. The user retries, or the post queue
/// does, so errors reach the screen at once.
Duration? noRetry(int count, Object error) => null;

@immutable
class Paged<T> {
  const Paged(
    this.items, {
    this.nextCursor,
    this.isLoadingMore = false,
    this.loadMoreError,
    this.cachedAt,
  });

  final List<T> items;
  final String? nextCursor;
  final bool isLoadingMore;
  final ErrorCode? loadMoreError;

  /// Set when these items were saved earlier and shown because of no internet.
  final DateTime? cachedAt;

  bool get hasMore => nextCursor != null;

  Paged<T> withItems(List<T> items) => Paged(
    items,
    nextCursor: nextCursor,
    isLoadingMore: isLoadingMore,
    loadMoreError: loadMoreError,
    cachedAt: cachedAt,
  );
}

abstract class PagedController<T> extends AsyncNotifier<Paged<T>> {
  /// Goes up when the list starts again, so older pages are dropped.
  int _epoch = 0;

  Object idOf(T item);

  Future<Page<T>> fetch(String? cursor);

  /// What `build` returns. A rebuild, for example after a filter change, drops
  /// requests that are still on their way.
  Future<Paged<T>> start() {
    ref.onDispose(() => _epoch++);
    return loadFirst();
  }

  Future<Paged<T>> loadFirst() async {
    final page = await fetch(null);
    return Paged(page.items, nextCursor: page.nextCursor);
  }

  /// Loads the first page again. Keeps what is shown if it fails, and throws
  /// [ApiException] so the screen can say why.
  Future<void> refresh() async {
    if (state.isLoading) {
      await future;
      return;
    }
    final epoch = ++_epoch;
    // After an error, any older items belong to an earlier filter.
    final hadItems = state.hasValue && !state.hasError;
    if (!hadItems) state = const AsyncLoading();
    try {
      final first = await loadFirst();
      if (ref.mounted && epoch == _epoch) state = AsyncData(first);
    } on ApiException catch (error, stack) {
      if (!ref.mounted || epoch != _epoch) return;
      if (!hadItems) {
        state = AsyncError(error, stack);
      } else {
        // A page request dropped by this refresh must not stay "loading".
        final shown = state.requireValue;
        state = AsyncData(
          Paged(
            shown.items,
            nextCursor: shown.nextCursor,
            cachedAt: shown.cachedAt,
          ),
        );
      }
      rethrow;
    }
  }

  /// Loads the next page. Call again to retry after an error.
  Future<void> loadMore() async {
    final before = state.value;
    if (state.isLoading ||
        before == null ||
        !before.hasMore ||
        before.isLoadingMore) {
      return;
    }
    final epoch = _epoch;
    state = AsyncData(
      Paged(before.items, nextCursor: before.nextCursor, isLoadingMore: true),
    );
    try {
      final page = await fetch(before.nextCursor);
      if (!ref.mounted || epoch != _epoch) return;
      // Read again: an item may have changed while this page loaded.
      final shown = state.requireValue.items;
      final ids = shown.map(idOf).toSet();
      state = AsyncData(
        Paged([
          ...shown,
          for (final item in page.items)
            if (ids.add(idOf(item))) item,
        ], nextCursor: page.nextCursor),
      );
    } on ApiException catch (error) {
      if (!ref.mounted || epoch != _epoch) return;
      state = AsyncData(
        Paged(
          state.requireValue.items,
          nextCursor: before.nextCursor,
          loadMoreError: error.code,
        ),
      );
    }
  }
}
