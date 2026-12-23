import '../storage/secure_store.dart';
import 'push_service.dart';

/// Makes this phone stop receiving the previous user's notifications.
class PushCleanup {
  PushCleanup(this._push, this._store);

  static const _key = 'push_to_delete';
  static const _wait = Duration(seconds: 30);

  final PushService _push;
  final SecureStore _store;
  Future<void> _last = Future.value();

  /// Done when no deletion is running. Wait for it before registering this
  /// phone for the next user, or the new address could be deleted.
  Future<void> get settled => _last;

  /// Deletes the push token on this phone. Without internet it is
  /// remembered for [retry]. Never throws.
  Future<void> start() => _enqueue(() async {
    await _store.write(_key, 'true');
    await _delete();
  });

  /// Call only while nobody is signed in.
  Future<void> retry() => _enqueue(() async {
    if (await _store.read(_key) != null) await _delete();
  });

  /// The next user has registered this phone, which takes the address away
  /// from the previous one.
  Future<void> notNeeded() => _enqueue(() => _store.delete(_key));

  Future<void> _delete() async {
    await _push.deleteToken().timeout(_wait);
    await _store.delete(_key);
  }

  Future<void> _enqueue(Future<void> Function() action) =>
      _last = _last.then((_) async {
        try {
          await action();
        } on Exception {
          return;
        }
      });
}
