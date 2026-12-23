import 'dart:async';

import 'package:aayo_kishan/features/auth/screens/setup_screen.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/auth/widgets/role_picker.dart';
import 'package:aayo_kishan/features/profile/data/profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import '../../support/order_auth_screens.dart';

const create = 'POST /v1/profile';

void main() {
  setUpAll(loadKisanFonts);
  late TestApp app;

  Future<void> open(
    WidgetTester tester, {
    UserRole? role = UserRole.consumer,
    String language = 'ne',
  }) async {
    app = TestApp();
    app.secure.values['session'] = '{"accessToken":"a1","refreshToken":"r1"}';
    app.server
      ..on('GET /v1/profile', (_) => refuse(403, 'profile_required'))
      ..on('POST /v1/auth/logout', (_) => ok(null, 204));
    await tester.runAsync(() async {
      await app.local.writeJson('device_installed.json', {'installed': true});
      await app.start();
    });
    expect(app.session, isA<NeedsProfile>());
    app.container.read(chosenRoleProvider.notifier).choose(role);
    await showScreen(tester, app, const SetupScreen(), language: language);
  }

  Future<void> fill(WidgetTester tester) async {
    for (final (index, text) in ['Nabin Rai ', 'Kavre', 'Panauti'].indexed) {
      await tester.enterText(find.byType(TextField).at(index), text);
    }
  }

  testWidgets('creates the profile with the role chosen before', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    app.server.on(create, (_) => ok(profileJson(role: 'consumer'), 201));
    await fill(tester);
    await tapText(tester, ne.actionContinue);
    final call = app.server.calls.lastWhere((c) => c.route == create);
    expect(call.body, {
      'role': 'consumer',
      'fullName': 'Nabin Rai',
      'district': 'Kavre',
      'municipality': 'Panauti',
      'language': 'ne',
    });
    expect(app.session, isA<SignedIn>());
  });

  testWidgets('asks for a role and every field first', (tester) async {
    setPhone(tester);
    await open(tester, role: null);
    await tapText(tester, ne.actionContinue);
    expect(find.text(ne.roleMissing), findsOneWidget);
    expect(find.text(ne.fieldRequired), findsNWidgets(3));
    expect(app.server.count(create), 0);
  });

  testWidgets('shows progress, then the error, and keeps the texts', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    final reply = Completer<Reply>();
    app.server.on(create, (_) => reply.future);
    await fill(tester);
    await tapText(tester, ne.actionContinue);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    reply.complete(refuse(500, 'internal'));
    await answer(tester);
    expect(find.text(ne.errorInternal), findsOneWidget);
    expect(find.text('Kavre'), findsOneWidget);
  });

  testWidgets('a wrong number can be left', (tester) async {
    setPhone(tester);
    await open(tester);
    await tapText(tester, ne.changePhone);
    expect(app.session, isA<SignedOut>());
  });

  for (final language in ['ne', 'en']) {
    testWidgets('is accessible and fits ($language)', (tester) async {
      setPhone(tester);
      await open(tester, role: null, language: language);
      await tapText(tester, app.languageTexts.actionContinue);
      await expectAccessible(tester);
      for (final scale in [1.0, 2.0]) {
        setPhone(tester, width: 320, textScale: scale);
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  }
}
