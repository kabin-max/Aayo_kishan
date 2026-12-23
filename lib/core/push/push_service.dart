/// Push notifications. The real version needs a Firebase project.
abstract interface class PushService {
  /// This phone's address, or null when push is off or not allowed.
  Future<String?> token();

  /// Makes the current address worthless. The next [token] is a new one.
  /// Throws an [Exception] without internet.
  Future<void> deleteToken();

  Stream<String> get tokenChanges;

  /// Ids of orders whose notification the user tapped.
  Stream<String> get openedOrders;
}

class NoPushService implements PushService {
  const NoPushService();

  @override
  Future<String?> token() async => null;

  @override
  Future<void> deleteToken() async {}

  @override
  Stream<String> get tokenChanges => const Stream.empty();

  @override
  Stream<String> get openedOrders => const Stream.empty();
}
