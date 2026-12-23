import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/state/session.dart';
import '../../features/auth/state/session_controller.dart';
import 'routes.dart';

/// Wraps the tabs of one role in its bottom navigation.
typedef TabsBuilder = Widget Function(
  BuildContext context,
  StatefulNavigationShell tabs,
);

typedef IdScreenBuilder = Widget Function(BuildContext context, String id);

/// The screens, passed in so that the router does not depend on the design.
class KisanScreens {
  const KisanScreens({
    required this.loading,
    required this.welcome,
    required this.setup,
    required this.farmerTabs,
    required this.produce,
    required this.addProduce,
    required this.requests,
    required this.consumerTabs,
    required this.browse,
    required this.listing,
    required this.orders,
    required this.order,
    required this.profile,
  });

  final WidgetBuilder loading;

  /// Phone number and code.
  final WidgetBuilder welcome;

  /// Role, name and place, right after the first sign in.
  final WidgetBuilder setup;

  /// Tabs in order: My produce, Requests, Profile.
  final TabsBuilder farmerTabs;
  final WidgetBuilder produce;
  final WidgetBuilder addProduce;
  final WidgetBuilder requests;

  /// Tabs in order: Browse, My orders, Profile.
  final TabsBuilder consumerTabs;
  final WidgetBuilder browse;
  final IdScreenBuilder listing;
  final WidgetBuilder orders;
  final IdScreenBuilder order;
  final WidgetBuilder profile;
}

/// Keep one [KisanScreens] for the whole life of the app: a new one makes a
/// new router and loses the current place.
final routerProvider = Provider.family<GoRouter, KisanScreens>((ref, screens) {
  final session = ValueNotifier<SessionState>(ref.read(sessionProvider));
  ref.listen(sessionProvider, (_, next) => session.value = next);
  final router = GoRouter(
    initialLocation: Routes.loading,
    refreshListenable: session,
    redirect: (context, state) => guard(session.value, state.uri),
    // An unknown address, for example from an old link.
    onException: (context, state, router) => router.go(Routes.loading),
    routes: _routes(screens),
  );
  ref.onDispose(() {
    router.dispose();
    session.dispose();
  });
  return router;
});

List<RouteBase> _routes(KisanScreens screens) => [
  _screen(Routes.loading, screens.loading),
  _screen(Routes.welcome, screens.welcome),
  _screen(Routes.setup, screens.setup),
  _tabs(screens.farmerTabs, [
    _screen(Routes.produce, screens.produce),
    _screen(Routes.requests, screens.requests),
    _screen(Routes.farmerProfile, screens.profile),
  ]),
  _tabs(screens.consumerTabs, [
    _screen(Routes.browse, screens.browse),
    _screen(Routes.orders, screens.orders),
    _screen(Routes.consumerProfile, screens.profile),
  ]),
  // Outside the tabs, so they cover the bottom navigation. Use `push`.
  _screen(Routes.addProduce, screens.addProduce),
  _idScreen(Routes.listing(':id'), screens.listing),
  _idScreen(Routes.order(':id'), screens.order),
];

GoRoute _screen(String path, WidgetBuilder builder) =>
    GoRoute(path: path, builder: (context, state) => builder(context));

GoRoute _idScreen(String path, IdScreenBuilder builder) => GoRoute(
  path: path,
  builder: (context, state) => builder(context, state.pathParameters['id']!),
);

StatefulShellRoute _tabs(TabsBuilder builder, List<GoRoute> tabs) =>
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => builder(context, shell),
      branches: [
        for (final tab in tabs) StatefulShellBranch(routes: [tab]),
      ],
    );
