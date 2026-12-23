import 'dart:io';

import 'package:aayo_kishan/core/background_work.dart';
import 'package:aayo_kishan/core/router/routes.dart';
import 'package:aayo_kishan/core/theme/kisan_theme.dart';
import 'package:aayo_kishan/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';

/// Real fonts, so that widths and heights are those on a phone.
Future<void> loadFonts() async {
  Future<ByteData> read(String name) async =>
      ByteData.sublistView(await File('assets/fonts/$name').readAsBytes());
  await (FontLoader(
    'JetBrainsMono',
  )..addFont(read('JetBrainsMono-Bold.ttf'))).load();
  await (FontLoader('Mukta')
        ..addFont(read('Mukta-Regular.ttf'))
        ..addFont(read('Mukta-Medium.ttf'))
        ..addFont(read('Mukta-SemiBold.ttf'))
        ..addFont(read('Mukta-Bold.ttf')))
      .load();
}

/// A farmer screen on a fake phone and server. Other screens are stand-ins
/// that show their own path.
class FarmerHost {
  FarmerHost(this.tester, {this.language = 'en'});

  final WidgetTester tester;
  final String language;
  final app = TestApp();
  final key = GlobalKey();

  AppLocalizations get l10n => lookupAppLocalizations(Locale(language));

  Future<void> open(
    Widget screen, {
    Size size = const Size(360, 780),
    double textScale = 1,
    bool settled = true,
    void Function()? beforeShow,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.runAsync(app.startSignedIn);
    beforeShow?.call();
    app.container.listen(backgroundWorkProvider, (_, _) {});

    Widget place(GoRouterState state) =>
        Scaffold(body: Text('at ${state.uri.path}'));
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(path: '/start', builder: (_, _) => screen),
        for (final path in [
          Routes.produce,
          Routes.addProduce,
          Routes.requests,
          Routes.order(':id'),
        ])
          GoRoute(path: path, builder: (_, state) => place(state)),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app.container,
        child: RepaintBoundary(
          key: key,
          child: MaterialApp.router(
            debugShowCheckedModeBanner: false,
            theme: buildKisanTheme(),
            locale: Locale(language),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: kisanLocalizationsDelegates,
            routerConfig: router,
          ),
        ),
      ),
    );
    if (settled) await settle();
  }

  /// Lets the fake server answer and the screen catch up.
  Future<void> settle() async {
    for (var i = 0; i < 12; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await settle();
  }

  Future<void> tapText(String text) => tap(find.text(text).last);

  /// Stops timers, which a widget test does not allow to outlive it.
  Future<void> close() async {
    await tester.pumpWidget(const SizedBox());
    app.container.dispose();
    await tester.pump(const Duration(seconds: 1));
  }
}

/// Runs [check] in both languages, on a small phone, with normal and with
/// the largest text.
void testSmallPhones(
  String name,
  Future<void> Function(FarmerHost host, Size size, double scale) check,
) {
  for (final language in ['ne', 'en']) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('$name fits 320 dp, $language, text x$scale', (tester) async {
        final host = FarmerHost(tester, language: language);
        // Tall, so that the lazy list builds everything.
        await check(host, const Size(320, 4000), scale);
        expect(tester.takeException(), isNull);
        await host.close();
      });
    }
  }
}

Future<void> expectAccessible(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}
