import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/json.dart';
import '../../../core/providers.dart';
import '../../../core/state/paged_controller.dart';
import '../../auth/state/session_controller.dart';
import '../data/listing.dart';

final myListingsProvider =
    AsyncNotifierProvider<MyListingsController, Paged<MyListing>>(
      MyListingsController.new,
      retry: noRetry,
    );

/// The farmer's listings on the server. Unsent ones are in
/// `postQueueStateProvider`.
class MyListingsController extends PagedController<MyListing> {
  @override
  Future<Paged<MyListing>> build() {
    ref.watch(userIdProvider);
    // Show a listing here as soon as the queue has posted it.
    final posted = ref
        .watch(postQueueProvider)
        .posted
        .listen((_) => ref.invalidateSelf());
    ref.onDispose(posted.cancel);
    return start();
  }

  @override
  Object idOf(MyListing item) => item.id;

  @override
  Future<Page<MyListing>> fetch(String? cursor) =>
      ref.read(listingsRepositoryProvider).mine(cursor: cursor);

  /// Stops selling. The farmer cannot undo this, so ask first.
  Future<void> close(String id) async {
    await ref.read(listingsRepositoryProvider).close(id);
    if (ref.mounted) ref.invalidateSelf();
  }
}
