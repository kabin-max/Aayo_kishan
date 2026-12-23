import 'package:uuid/uuid.dart';

import '../../../core/api/json.dart';
import '../../../core/storage/local_store.dart';

typedef PendingRequest = ({String id, double quantityKg, bool isOld});

/// Remembers the id of a buy request until the server's answer is known.
///
/// The server gives the same order back for the same id, so trying again
/// after a lost answer, or after a restart, cannot order twice.
class PendingRequests {
  PendingRequests(this._store, this._now);

  /// After this long, a request nobody answered has expired on the server.
  static const _validFor = Duration(hours: 24);

  final LocalStore _store;
  final DateTime Function() _now;

  static String _file(String listingId) =>
      '${StorePrefix.request}$listingId.json';

  /// The unanswered request for this listing, if any.
  Future<PendingRequest?> find(String userId, String listingId) async {
    try {
      final saved = await _store.readJson(_file(listingId));
      if (saved == null || saved['userId'] != userId) return null;
      return (
        id: saved['id']! as String,
        quantityKg: asDouble(saved['quantityKg']),
        isOld: _now().difference(asTime(saved['madeAt'])) >= _validFor,
      );
    } on Object {
      return null;
    }
  }

  /// Makes and remembers the id of a new request.
  Future<String> create(
    String userId,
    String listingId,
    double quantityKg,
  ) async {
    final id = const Uuid().v4();
    try {
      await _store.writeJson(_file(listingId), {
        'id': id,
        'userId': userId,
        'quantityKg': quantityKg,
        'madeAt': _now().toUtc().toIso8601String(),
      });
    } on Exception {
      // Without storage the request still works, only a retry is not safe.
    }
    return id;
  }

  /// Forgets the requests that the server has answered.
  Future<void> answered(Iterable<String> orderIds) =>
      _forget((saved) => orderIds.contains(saved['id']));

  /// Removes what other accounts left on this phone.
  Future<void> keepOnly(String userId) =>
      _forget((saved) => saved['userId'] != userId);

  Future<void> _forget(bool Function(Json saved) test) async {
    try {
      for (final name in await _store.names()) {
        if (!name.startsWith(StorePrefix.request)) continue;
        final saved = await _store.readJson(name);
        if (saved == null || test(saved)) await _store.delete(name);
      }
    } on Exception {
      return;
    }
  }
}
