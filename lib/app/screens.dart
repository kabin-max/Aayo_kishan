import '../core/router/router.dart';
import '../features/auth/screens/setup_screen.dart';
import '../features/auth/screens/welcome_screen.dart';
import '../features/listings/screens/add_produce_screen.dart';
import '../features/listings/screens/browse_screen.dart';
import '../features/listings/screens/listing_detail_screen.dart';
import '../features/listings/screens/my_produce_screen.dart';
import '../features/orders/screens/my_orders_screen.dart';
import '../features/orders/screens/order_detail_screen.dart';
import '../features/orders/screens/requests_screen.dart';
import '../features/profile/screens/profile_screen.dart';
import 'loading_screen.dart';
import 'role_tabs.dart';

final kisanScreens = KisanScreens(
  loading: (_) => const LoadingScreen(),
  welcome: (_) => const WelcomeScreen(),
  setup: (_) => const SetupScreen(),
  farmerTabs: (_, tabs) => FarmerTabs(tabs: tabs),
  produce: (_) => const MyProduceScreen(),
  addProduce: (_) => const AddProduceScreen(),
  requests: (_) => const RequestsScreen(),
  consumerTabs: (_, tabs) => ConsumerTabs(tabs: tabs),
  browse: (_) => const BrowseScreen(),
  listing: (_, id) => ListingDetailScreen(id: id),
  orders: (_) => const MyOrdersScreen(),
  order: (_, id) => OrderDetailScreen(id: id),
  profile: (_) => const ProfileScreen(),
);
