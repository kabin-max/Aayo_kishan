import 'package:aayo_kishan/core/router/router.dart';
import 'package:aayo_kishan/core/router/routes.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:aayo_kishan/features/profile/data/profile.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/json.dart';

SignedIn as(String role) => SignedIn(Profile.fromJson(profileJson(role: role)));

class _Session extends SessionController {
  @override
  SessionState build() => const SessionLoading();

  void become(SessionState next) => state = next;
}

void main() {
  String? go(SessionState session, String to) => guard(session, Uri.parse(to));

  test('gates by session', () {
    expect(go(const SessionLoading(), '/loading'), isNull);
    expect(go(const SignedOut(), '/loading'), '/welcome');
    expect(go(const SignedOut(), '/welcome'), isNull);
    expect(go(const NeedsProfile(), '/welcome'), '/setup');
    expect(go(const NeedsProfile(), '/setup'), isNull);
    expect(go(as('farmer'), '/loading'), Routes.produce);
    expect(go(as('consumer'), '/setup'), Routes.browse);
  });

  test('keeps each role out of the other screens', () {
    expect(go(as('farmer'), Routes.browse), Routes.produce);
    expect(go(as('farmer'), Routes.addProduce), isNull);
    expect(go(as('consumer'), Routes.requests), Routes.browse);
    expect(go(as('consumer'), Routes.listing('l1')), isNull);
    expect(go(as('farmer'), Routes.order('o1')), isNull);
    expect(go(as('consumer'), Routes.order('o1')), isNull);
  });

  test('a deep link survives the gates', () {
    final loading = go(const SessionLoading(), '/orders/o1')!;
    expect(loading, '/loading?from=%2Forders%2Fo1');
    final welcome = go(const SignedOut(), loading)!;
    expect(go(as('farmer'), welcome), '/orders/o1');
  });

  test('ignores a deep link that is not allowed', () {
    for (final from in [
      Routes.browse,
      '/welcome',
      'https://evil.test/',
      '//evil.test/x',
    ]) {
      final target = '/welcome?from=${Uri.encodeQueryComponent(from)}';
      expect(go(as('farmer'), target), Routes.produce, reason: from);
    }
  });

  testWidgets('the router follows the session', (tester) async {
    final container = ProviderContainer.test(
      overrides: [sessionProvider.overrideWith(_Session.new)],
    );
    WidgetBuilder text(String value) =>
        (_) => Text(value, textDirection: TextDirection.ltr);
    final screens = KisanScreens(
      loading: text('loading'),
      welcome: text('welcome'),
      setup: text('setup'),
      farmerTabs: (_, tabs) => tabs,
      produce: text('produce'),
      addProduce: text('add'),
      requests: text('requests'),
      consumerTabs: (_, tabs) => tabs,
      browse: text('browse'),
      listing: (_, id) => Text('listing $id'),
      orders: text('orders'),
      order: (_, id) => Text('order $id'),
      profile: text('profile'),
    );
    final router = container.read(routerProvider(screens));
    final session = container.read(sessionProvider.notifier) as _Session;
    await tester.pumpWidget(
      WidgetsApp.router(color: const Color(0xFFFFFFFF), routerConfig: router),
    );
    Future<void> shows(String value) async {
      await tester.pumpAndSettle();
      expect(find.text(value), findsOneWidget);
    }

    await shows('loading');
    session.become(const SignedOut());
    await shows('welcome');
    session.become(as('farmer'));
    await shows('produce');
    router.go(Routes.requests);
    await shows('requests');
    router.push(Routes.order('o7')).ignore();
    await shows('order o7');
    router.go('/nowhere');
    await shows('produce');
    session.become(const SignedOut());
    await shows('welcome');
  });
}
