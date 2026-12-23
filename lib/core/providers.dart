import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../features/auth/data/auth_repository.dart';
import '../features/auth/data/device_tokens_repository.dart';
import '../features/auth/data/ending_sessions.dart';
import '../features/listings/data/events_repository.dart';
import '../features/listings/data/listings_repository.dart';
import '../features/listings/data/post_queue.dart';
import '../features/listings/data/reports_repository.dart';
import '../features/orders/data/orders_repository.dart';
import '../features/orders/data/pending_requests.dart';
import '../features/profile/data/profile_repository.dart';
import 'api/api_client.dart';
import 'api/api_config.dart';
import 'api/token_store.dart';
import 'device/coarse_location.dart';
import 'device/network_status.dart';
import 'device/photo_picker.dart';
import 'device/pickup_location.dart';
import 'push/push_cleanup.dart';
import 'push/push_service.dart';
import 'storage/local_store.dart';
import 'storage/secure_store.dart';

// The phone. Tests replace these with fakes.

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

final secureStoreProvider = Provider<SecureStore>(
  (ref) => const DeviceSecureStore(),
);

final localStoreProvider = Provider<LocalStore>(
  (ref) => kIsWeb
      ? SecureBackedLocalStore(ref.watch(secureStoreProvider))
      : FileStore(() async {
          final support = await getApplicationSupportDirectory();
          return Directory('${support.path}/kisan');
        }),
);

final networkStatusProvider = Provider<NetworkStatus>(
  (ref) => DeviceNetworkStatus(),
);

final photoPickerProvider = Provider<PhotoPicker>((ref) => DevicePhotoPicker());

final photoCompressorProvider = Provider((ref) => const PhotoCompressor());

final coarseLocationProvider = Provider<CoarseLocation>(
  (ref) => DeviceCoarseLocation(),
);

final pickupLocationProvider = Provider<PickupLocation>(
  (ref) => DevicePickupLocation(),
);

final pushServiceProvider = Provider<PushService>(
  (ref) => const NoPushService(),
);

/// For the "No internet" banner.
final isOnlineProvider = StreamProvider<bool>((ref) async* {
  final network = ref.watch(networkStatusProvider);
  yield await network.isOnline();
  yield* network.changes;
});

// The API.

final apiConfigProvider = Provider((ref) => ApiConfig.fromEnvironment());

final tokenStoreProvider = Provider(
  (ref) => TokenStore(ref.watch(secureStoreProvider)),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final client = ApiClient(
    config: ref.watch(apiConfigProvider),
    tokens: ref.watch(tokenStoreProvider),
  );
  ref.onDispose(client.close);
  return client;
});

final authRepositoryProvider = Provider(
  (ref) => AuthRepository(
    ref.watch(apiClientProvider),
    ref.watch(tokenStoreProvider),
    ref.watch(secureStoreProvider),
  ),
);

final endingSessionsProvider = Provider(
  (ref) => EndingSessions(
    ref.watch(apiClientProvider),
    ref.watch(secureStoreProvider),
  ),
);

final pushCleanupProvider = Provider(
  (ref) => PushCleanup(
    ref.watch(pushServiceProvider),
    ref.watch(secureStoreProvider),
  ),
);

final deviceTokensRepositoryProvider = Provider(
  (ref) => DeviceTokensRepository(ref.watch(apiClientProvider)),
);

final profileRepositoryProvider = Provider(
  (ref) => ProfileRepository(ref.watch(apiClientProvider)),
);

final listingsRepositoryProvider = Provider(
  (ref) => ListingsRepository(ref.watch(apiClientProvider)),
);

final photosRepositoryProvider = Provider(
  (ref) => PhotosRepository(ref.watch(apiClientProvider)),
);

final reportsRepositoryProvider = Provider(
  (ref) => ReportsRepository(ref.watch(apiClientProvider)),
);

final eventsRepositoryProvider = Provider(
  (ref) => EventsRepository(ref.watch(apiClientProvider)),
);

final ordersRepositoryProvider = Provider(
  (ref) => OrdersRepository(
    ref.watch(apiClientProvider),
    ref.watch(pendingRequestsProvider),
    ref.watch(clockProvider),
  ),
);

final pendingRequestsProvider = Provider(
  (ref) =>
      PendingRequests(ref.watch(localStoreProvider), ref.watch(clockProvider)),
);

final reviewsRepositoryProvider = Provider(
  (ref) => ReviewsRepository(ref.watch(apiClientProvider)),
);

final postQueueProvider = Provider<PostQueue>((ref) {
  final queue = PostQueue(
    store: ref.watch(localStoreProvider),
    photos: ref.watch(photosRepositoryProvider),
    listings: ref.watch(listingsRepositoryProvider),
    now: ref.watch(clockProvider),
  );
  ref.onDispose(queue.close);
  return queue;
});
