import 'dart:io';

import 'package:aayo_kishan/core/router/routes.dart';
import 'package:aayo_kishan/core/theme/kisan_theme.dart';
import 'package:aayo_kishan/features/listings/screens/browse_screen.dart';
import 'package:aayo_kishan/features/listings/screens/listing_detail_screen.dart';
import 'package:aayo_kishan/features/orders/screens/my_orders_screen.dart';
import 'package:aayo_kishan/features/profile/state/locale_controller.dart';
import 'package:aayo_kishan/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// The app's own fonts, so that text has its real size.
Future<void> loadKisanFonts() async {
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('assets/fonts/$name').readAsBytes());
  await (FontLoader(
    'JetBrainsMono',
  )..addFont(read('JetBrainsMono-Bold.ttf'))).load();
  final mukta = FontLoader('Mukta');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    mukta.addFont(read('Mukta-$weight.ttf'));
  }
  await mukta.load();
}

final nepali = lookupAppLocalizations(const Locale('ne'));
final english = lookupAppLocalizations(const Locale('en'));

/// The three buyer screens on a fake phone and server. An order opens as the
/// text "order o1".
class BuyerApp {
  BuyerApp(this.tester);

  final WidgetTester tester;
  final app = TestApp();
  late GoRouter router;

  FakeServer get server => app.server;

  Future<void> open(
    String location, {
    String language = 'ne',
    double textScale = 1,
    Size size = const Size(360, 720),
    bool wait = true,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.runAsync(() async {
      await app.startSignedIn(role: 'consumer');
      await app.container.read(localeProvider.notifier).use(language);
    });
    router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(path: Routes.browse, builder: (_, _) => const BrowseScreen()),
        GoRoute(path: Routes.orders, builder: (_, _) => const MyOrdersScreen()),
        GoRoute(
          path: Routes.listing(':id'),
          builder: (_, state) =>
              ListingDetailScreen(id: state.pathParameters['id']!),
        ),
        GoRoute(
          path: Routes.order(':id'),
          builder: (_, state) =>
              Scaffold(body: Text('order ${state.pathParameters['id']}')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app.container,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            theme: buildKisanTheme(),
            locale: ref.watch(localeProvider),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: kisanLocalizationsDelegates,
            routerConfig: router,
          ),
        ),
      ),
    );
    if (wait) await settle();
  }

  /// Lets the fake server answer and animations finish.
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> tap(Finder target) async {
    await tester.tap(target);
    await settle();
  }

  Future<void> tapText(String text) => tap(find.text(text));

  /// Tap size, labels and contrast of what is on the screen now.
  Future<void> meetsGuidelines() async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  /// Scrolls through the main list, so that all of it is laid out.
  Future<void> scrollThrough() async {
    for (var i = 0; i < 8; i++) {
      await tester.drag(
        find.byType(Scrollable).last,
        const Offset(0, -300),
        warnIfMissed: false,
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    await settle();
    expect(tester.takeException(), isNull);
  }
}

/// Runs [body] on the smallest phone in both languages, with normal and
/// double text.
void testSmallPhone(String name, Future<void> Function(SmallPhone phone) body) {
  for (final language in ['ne', 'en']) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$name, $language at ${scale * 100}%', (tester) async {
        await body(
          SmallPhone(BuyerApp(tester), language: language, textScale: scale),
        );
        expect(tester.takeException(), isNull);
      });
    }
  }
}

class SmallPhone {
  SmallPhone(this.buyer, {required this.language, required this.textScale});

  final BuyerApp buyer;
  final String language;
  final double textScale;

  AppLocalizations get l10n => language == 'ne' ? nepali : english;

  Future<void> open(String location) => buyer.open(
    location,
    language: language,
    textScale: textScale,
    size: const Size(320, 568),
  );
}
