import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/state/paged_controller.dart';
import '../../auth/state/session_controller.dart';
import '../data/events_repository.dart';
import '../data/listing.dart';
import 'browse_controller.dart';

/// The listing as the feed already has it, to show at once while
/// [listingDetailProvider] loads.
final listingPreviewProvider = Provider.autoDispose.family<Listing?, String>((
  ref,
  id,
) {
  final feed = ref.watch(browseProvider).value;
  return feed?.items.where((l) => l.id == id).firstOrNull;
});

/// The listing from the server, or from the feed when there is no internet.
final listingDetailProvider = FutureProvider.autoDispose
    .family<Listing, String>((ref, id) async {
      ref.watch(userIdProvider);
      try {
        final listing = await ref.watch(listingsRepositoryProvider).get(id);
        if (!ref.mounted) return listing;
        final district = ref.read(sessionProvider).profile?.district;
        if (district != null) {
          unawaited(
            ref
                .read(eventsRepositoryProvider)
                .log(
                  EventType.view,
                  produceTypeId: listing.produceTypeId,
                  district: district,
                ),
          );
        }
        return listing;
      } on ApiException catch (error) {
        if (!ref.mounted) rethrow;
        final preview = ref.read(listingPreviewProvider(id));
        if (!error.isConnection || preview == null) rethrow;
        return preview;
      }
    }, retry: noRetry);
