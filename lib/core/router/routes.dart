import '../../features/auth/state/session.dart';
import '../../features/profile/data/profile.dart';

abstract final class Routes {
  static const loading = '/loading';
  static const welcome = '/welcome';
  static const setup = '/setup';

  static const farmer = '/farmer';
  static const produce = '$farmer/produce';
  static const addProduce = '$farmer/produce/new';
  static const requests = '$farmer/requests';
  static const farmerProfile = '$farmer/profile';

  static const consumer = '/consumer';
  static const browse = '$consumer/browse';
  static const orders = '$consumer/orders';
  static const consumerProfile = '$consumer/profile';

  static String listing(String id) => '$consumer/listings/$id';
  static String order(String id) => '/orders/$id';

  /// Query parameter holding where to go after signing in.
  static const from = 'from';
}

/// Decides whether [target] is allowed, and where to go instead. Null means
/// it is allowed. The server checks every rule again.
String? guard(SessionState session, Uri target) {
  final path = target.path;
  switch (session) {
    case SessionLoading():
      return path == Routes.loading ? null : _gate(Routes.loading, target);
    case SignedOut():
      return path == Routes.welcome ? null : _gate(Routes.welcome, target);
    case NeedsProfile():
      return path == Routes.setup ? null : _gate(Routes.setup, target);
    case SignedIn(:final profile):
      final home = homeFor(profile.role);
      if (_isGate(path)) {
        final from = Uri.tryParse(target.queryParameters[Routes.from] ?? '');
        return from != null && _canOpen(profile.role, from.path)
            ? from.toString()
            : home;
      }
      return _canOpen(profile.role, path) ? null : home;
  }
}

/// Admins work in the database for now, and see the app as a buyer does.
String homeFor(UserRole role) =>
    role == UserRole.farmer ? Routes.produce : Routes.browse;

bool _isGate(String path) =>
    path == Routes.loading || path == Routes.welcome || path == Routes.setup;

bool _canOpen(UserRole role, String path) {
  final own = role == UserRole.farmer ? Routes.farmer : Routes.consumer;
  return path.startsWith('$own/') || path.startsWith('/orders/');
}

/// Remembers a deep link, for example from a notification, across the gates.
String _gate(String gate, Uri target) {
  final from = _isGate(target.path)
      ? target.queryParameters[Routes.from]
      : target.path == '/'
      ? null
      : target.path;
  return Uri(
    path: gate,
    queryParameters: from == null ? null : {Routes.from: from},
  ).toString();
}
