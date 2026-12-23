import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/api/json.dart';
import '../../../core/providers.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/storage/local_store.dart';
import '../../auth/state/session_controller.dart';
import '../data/produce_type.dart';

const _file = '${StorePrefix.cache}produce_types.json';

/// The picture grid. Saved on the phone, because a farmer needs it to prepare
/// a listing without internet.
final produceTypesProvider = FutureProvider<List<ProduceType>>((ref) async {
  ref.watch(userIdProvider);
  final store = ref.watch(localStoreProvider);
  try {
    final types = await ref.watch(listingsRepositoryProvider).produceTypes();
    await store.writeJson(_file, {
      'items': [for (final type in types) type.toJson()],
    });
    return types;
  } on ApiException catch (error) {
    final saved = await store.readJson(_file);
    if (!error.isRetryable || saved == null) rethrow;
    return Page.fromJson(saved, ProduceType.fromJson).items;
  }
}, retry: noRetry);
