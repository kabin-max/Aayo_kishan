import 'dart:async';

import 'package:aayo_kishan/app/screens.dart';
import 'package:aayo_kishan/core/router/router.dart';
import 'package:aayo_kishan/features/auth/screens/code_screen.dart';
import 'package:aayo_kishan/features/auth/screens/setup_screen.dart';
import 'package:aayo_kishan/features/auth/screens/welcome_screen.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/auth/widgets/role_picker.dart';
import 'package:aayo_kishan/features/profile/data/profile.dart';
import 'package:aayo_kishan/core/theme/kisan_theme.dart';
import 'package:aayo_kishan/l10n/l10n.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import '../../support/order_auth_screens.dart';

const otp = 'POST /v1/auth/otp';
const verify = 'POST /v1/auth/verify';

void main() {
  setUpAll(loadKisanFonts);
  late TestApp app;

  Future<void> open(WidgetTester tester, {String language = 'ne'}) async {
    app = TestApp();
    var codes = 0;
    app.server.on(otp, (_) => ok({'challengeId': 'ch${++codes}'}));
    await tester.runAsync(app.start);
    await showScreen(tester, app, const WelcomeScreen(), language: language);
  }

  Future<void> sendCode(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField), '९८०००००००१');
    await tapText(tester, app.languageTexts.sendCode);
  }

  testWidgets('signs in with the code and keeps the chosen role', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    app.server.on(verify, (_) => ok(sessionJson()));
    await tapText(tester, ne.roleConsumerName);
    await sendCode(tester);
    expect(app.server.calls.last.body['phone'], '+9779800000001');
    expect(find.text(ne.codeNewestOnly), findsOneWidget);

    // Pasting the whole message works too.
    await tester.enterText(find.byType(TextField), 'Kisan code: 123 456.');
    await tapText(tester, ne.verifyCode);
    expect(app.server.calls.last.body['challengeId'], 'ch1');
    expect(app.server.calls.last.body['code'], '123456');
    expect(app.session, isA<NeedsProfile>());
    expect(app.container.read(chosenRoleProvider), UserRole.consumer);
  });

  testWidgets('a wrong number is refused without asking the server', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    await tester.enterText(find.byType(TextField), '12345');
    await tapText(tester, ne.sendCode);
    expect(find.text(ne.phoneInvalid), findsOneWidget);
    expect(app.server.count(otp), 0);
  });

  testWidgets('shows that a code is being sent, then why it failed', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    final reply = Completer<Reply>();
    app.server.on(otp, (_) => reply.future);
    await sendCode(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.text(ne.sendCode));
    await answer(tester);
    expect(app.server.count(otp), 1);

    reply.complete(refuse(429, 'otp_rate_limited'));
    await answer(tester);
    expect(find.text(ne.errorOtpRateLimited), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('a wrong code can be entered again', (tester) async {
    setPhone(tester);
    await open(tester);
    app.server.on(verify, (_) => refuse(401, 'invalid_code'));
    await sendCode(tester);
    await tester.enterText(find.byType(TextField), '12');
    await tapText(tester, ne.verifyCode);
    expect(find.text(ne.codeIncomplete), findsOneWidget);
    expect(app.server.count(verify), 0);

    await tester.enterText(find.byType(TextField), '111111');
    await tapText(tester, ne.verifyCode);
    expect(find.text(ne.errorInvalidCode), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('sending again waits a minute and uses the newest code', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    app.server.on(verify, (_) => ok(sessionJson()));
    await sendCode(tester);
    await tester.tap(find.text(ne.resendCodeIn('६०')));
    await answer(tester);
    expect(app.server.count(otp), 1);

    app.now = app.now.add(const Duration(seconds: 61));
    await tester.pump(const Duration(seconds: 1));
    await tapText(tester, ne.resendCode);
    expect(app.server.count(otp), 2);
    expect(find.text(ne.resendCodeIn('६०')), findsOneWidget);

    await tester.enterText(find.byType(TextField), '123456');
    await tapText(tester, ne.verifyCode);
    expect(app.server.calls.last.body['challengeId'], 'ch2');
  });

  testWidgets('the number can be changed after sending', (tester) async {
    setPhone(tester);
    await open(tester);
    await sendCode(tester);
    await tapText(tester, ne.changePhone);
    expect(find.text(ne.sendCode), findsOneWidget);
    // The number is still there to correct.
    expect(find.text('९८०००००००१'), findsOneWidget);
  });

  testWidgets('the code has its own page, without the roles', (tester) async {
    setPhone(tester);
    await open(tester);
    await tapText(tester, ne.roleFarmerName);
    await sendCode(tester);
    expect(find.byType(CodeScreen), findsOneWidget);
    expect(find.byType(RolePicker), findsNothing);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await answer(tester);
    expect(find.byType(CodeScreen), findsNothing);
    expect(find.byType(RolePicker), findsOneWidget);
    expect(app.container.read(chosenRoleProvider), UserRole.farmer);
  });

  testWidgets('the real router leaves the code page after signing in', (
    tester,
  ) async {
    setPhone(tester);
    app = TestApp();
    app.server
      ..on(otp, (_) => ok({'challengeId': 'ch1'}))
      ..on(verify, (_) => ok(sessionJson()));
    await tester.runAsync(app.start);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: app.container,
        child: MaterialApp.router(
          theme: buildKisanTheme(),
          locale: const Locale('ne'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: kisanLocalizationsDelegates,
          routerConfig: app.container.read(routerProvider(kisanScreens)),
        ),
      ),
    );
    await answer(tester);
    await sendCode(tester);
    expect(find.byType(CodeScreen), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tapText(tester, ne.verifyCode);
    expect(find.byType(SetupScreen), findsOneWidget);
    expect(find.byType(CodeScreen, skipOffstage: false), findsNothing);
  });

  testWidgets('says to sign in again when the server ended the session', (
    tester,
  ) async {
    setPhone(tester);
    app = TestApp();
    await tester.runAsync(() async {
      await app.startSignedIn();
      app.server
        ..on('GET /v1/profile', (_) => refuse(401, 'unauthenticated'))
        ..on(
          'POST /v1/auth/refresh',
          (_) => refuse(401, 'invalid_refresh_token'),
        );
      await app.reloadProfile();
      await until(() => app.session is SignedOut);
    });
    await showScreen(tester, app, const WelcomeScreen());
    expect(find.text(ne.sessionExpired), findsOneWidget);
  });

  for (final language in ['ne', 'en']) {
    testWidgets('both steps are accessible and fit ($language)', (
      tester,
    ) async {
      setPhone(tester);
      await open(tester, language: language);
      await expectAccessible(tester);
      await sendCode(tester);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pump(const Duration(milliseconds: 300));
      await expectAccessible(tester);
      for (final scale in [1.0, 2.0]) {
        setPhone(tester, width: 320, textScale: scale);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
      await tapText(tester, app.languageTexts.changePhone);
      expect(tester.takeException(), isNull);
    });
  }
}
