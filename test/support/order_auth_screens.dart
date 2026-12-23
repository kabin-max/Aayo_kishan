import 'dart:io';

import 'package:aayo_kishan/core/theme/kisan_theme.dart';
import 'package:aayo_kishan/features/auth/state/session_controller.dart';
import 'package:aayo_kishan/features/profile/state/locale_controller.dart';
import 'package:aayo_kishan/l10n/l10n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'fakes.dart';

/// Helpers for the login, setup, profile and order detail screen tests.

final ne = lookupAppLocalizations(const Locale('ne'));
final en = lookupAppLocalizations(const Locale('en'));

Future<void> loadKisanFonts() async {
  Future<ByteData> read(String path) async =>
      ByteData.sublistView(await File(path).readAsBytes());
  await (FontLoader(
    'JetBrainsMono',
  )..addFont(read('assets/fonts/JetBrainsMono-Bold.ttf'))).load();
  final mukta = FontLoader('Mukta');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    mukta.addFont(read('assets/fonts/Mukta-$weight.ttf'));
  }
  await mukta.load();
}

void setPhone(
  WidgetTester tester, {
  double width = 360,
  double height = 2400,
  double textScale = 1,
}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Shows one screen of [app]. Other addresses show their path as text.
Future<void> showScreen(
  WidgetTester tester,
  TestApp app,
  Widget screen, {
  String language = 'ne',
}) async {
  await tester.runAsync(
    () => app.container.read(localeProvider.notifier).use(language),
  );
  final router = GoRouter(
    initialLocation: '/screen',
    routes: [
      GoRoute(path: '/screen', builder: (_, _) => screen),
      GoRoute(
        path: '/:a/:b',
        builder: (_, state) => Scaffold(body: Text(state.uri.path)),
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
  await answer(tester);
}

/// Lets the fake server answer and shows the result. Real time passes, because
/// the API client does not run on the test clock.
Future<void> answer(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.runAsync(settle);
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).last);
  await tester.tap(find.text(text).last);
  await answer(tester);
}

Future<void> expectAccessible(WidgetTester tester) async {
  final handle = tester.ensureSemantics();
  await tester.pump();
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  handle.dispose();
}

/// Answers the platform channel that opens other apps. Returns what was opened.
List<String> fakeLauncher({required bool works}) {
  final opened = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    opened.add((call.arguments as Map)['url'] as String);
    return works;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return opened;
}

extension TestAppTexts on TestApp {
  AppLocalizations get languageTexts =>
      lookupAppLocalizations(container.read(localeProvider));

  Future<void> reloadProfile() =>
      container.read(sessionProvider.notifier).reloadProfile();
}
