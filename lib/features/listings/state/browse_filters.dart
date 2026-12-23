import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/device/coarse_location.dart';
import '../../../core/limits.dart';
import '../../../core/providers.dart';
import '../../auth/state/session_controller.dart';
import '../data/events_repository.dart';
import '../data/listings_repository.dart';
import '../data/produce_type.dart';
import 'produce_types.dart';

final browseFiltersProvider =
    NotifierProvider<BrowseFiltersController, BrowseFilters>(
      BrowseFiltersController.new,
    );

class BrowseFiltersController extends Notifier<BrowseFilters> {
  static const typingPause = Duration(milliseconds: 350);
  static const defaultRadiusKm = 25;

  Timer? _typing;

  @override
  BrowseFilters build() {
    ref.watch(userIdProvider);
    ref.onDispose(() => _typing?.cancel());
    return const BrowseFilters();
  }

  /// Call on every keystroke. Searches once typing stops.
  void search(String text) {
    _typing?.cancel();
    _typing = Timer(typingPause, () {
      final query = String.fromCharCodes(
        text.trim().runes.take(Limits.searchLength),
      ).trim();
      if (query == state.query) return;
      state = _copy(query: query);
      if (query.isNotEmpty) unawaited(_logSearch(query));
    });
  }

  void showCategory(ProduceCategory? category) => state = BrowseFilters(
    query: state.query,
    category: category,
    near: state.near,
    radiusKm: state.radiusKm,
  );

  /// Asks for the location. Throws [LocationException].
  Future<void> showNearby({int radiusKm = defaultRadiusKm}) async {
    final near = await ref.read(coarseLocationProvider).current();
    if (ref.mounted) state = _copy(near: near, radiusKm: radiusKm);
  }

  void showEverywhere() =>
      state = BrowseFilters(query: state.query, category: state.category);

  BrowseFilters _copy({String? query, LatLng? near, int? radiusKm}) =>
      BrowseFilters(
        query: query ?? state.query,
        category: state.category,
        near: near ?? state.near,
        radiusKm: radiusKm ?? state.radiusKm,
      );

  /// Records which vegetable people look for, not the words they typed.
  Future<void> _logSearch(String query) async {
    final district = ref.read(sessionProvider).profile?.district;
    if (district == null) return;
    final List<ProduceType> types;
    try {
      types = await ref.read(produceTypesProvider.future);
    } on ApiException {
      return;
    }
    if (!ref.mounted) return;
    final found = types.where((t) => matchesName(query, t.nameNe, t.nameEn));
    if (found.length != 1) return;
    await ref
        .read(eventsRepositoryProvider)
        .log(
          EventType.search,
          produceTypeId: found.single.id,
          district: district,
        );
  }
}
