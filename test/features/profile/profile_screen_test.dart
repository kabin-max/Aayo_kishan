import 'dart:async';

import 'package:aayo_kishan/core/providers.dart';
import 'package:aayo_kishan/features/auth/state/session.dart';
import 'package:aayo_kishan/features/listings/data/listings_repository.dart';
import 'package:aayo_kishan/features/profile/screens/profile_screen.dart';
import 'package:aayo_kishan/features/profile/state/locale_controller.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/fakes.dart';
import '../../support/json.dart';
import '../../support/order_auth_screens.dart';

const update = 'PATCH /v1/profile';
const logoutAll = 'POST /v1/auth/logout-all';

final unsentListing = NewListing(
  id: 'l1',
  produceTypeId: 1,
  quantityKg: 40,
  pricePerKg: 80,
  district: 'Kavre',
  municipality: 'Panauti',
  location: null,
  availableUntil: DateTime(2026, 12, 30),
);

void main() {
  setUpAll(loadKisanFonts);
  late TestApp app;

  Future<void> open(
    WidgetTester tester, {
    String role = 'farmer',
    String language = 'ne',
  }) async {
    app = TestApp();
    await tester.runAsync(() => app.startSignedIn(role: role));
    await showScreen(tester, app, const ProfileScreen(), language: language);
  }

  testWidgets('saves only what changed', (tester) async {
    setPhone(tester);
    await open(tester);
    expect(find.text(ne.roleFarmerName), findsOneWidget);
    expect(find.text('+977 9800000001'), findsOneWidget);
    app.server.on(
      update,
      (_) => ok({...profileJson(), 'district': 'Lalitpur'}),
    );
    await tester.enterText(find.byType(TextField).at(1), 'Lalitpur ');
    await tapText(tester, ne.actionSave);
    expect(app.server.calls.last.body, {'district': 'Lalitpur'});
    expect(find.text(ne.profileSaved), findsOneWidget);
    expect(app.session.profile!.district, 'Lalitpur');
  });

  testWidgets('an empty field is not sent', (tester) async {
    setPhone(tester);
    await open(tester);
    await tester.enterText(find.byType(TextField).first, ' ');
    await tapText(tester, ne.actionSave);
    expect(find.text(ne.fieldRequired), findsOneWidget);
    expect(app.server.count(update), 0);
  });

  testWidgets('changing the language changes the screen at once', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    app.server.on(update, (_) => refuse(500, 'internal'));
    await tapText(tester, 'English');
    expect(find.text(en.actionSave), findsOneWidget);
    expect(app.container.read(localeProvider).languageCode, 'en');
  });

  testWidgets('signing out everywhere works while saving hangs or is limited', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    final reply = Completer<Reply>();
    app.server
      ..on(update, (_) => reply.future)
      ..on(logoutAll, (_) => refuse(500, 'internal'));
    await tester.enterText(find.byType(TextField).first, 'Maya');
    await tapText(tester, ne.actionSave);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Without the server's answer the user stays signed in and sees why.
    await tapText(tester, ne.signOutEverywhere);
    await tapText(tester, ne.signOutEverywhere);
    expect(app.server.count(logoutAll), 1);
    expect(find.text(ne.errorInternal), findsOneWidget);
    expect(app.session, isA<SignedIn>());

    reply.complete(refuse(429, 'rate_limited'));
    await answer(tester);
    expect(find.text(ne.errorRateLimited), findsOneWidget);
    app.server.on(logoutAll, (_) => ok(null, 204));
    await tapText(tester, ne.signOutEverywhere);
    await tapText(tester, ne.signOutEverywhere);
    expect(app.session, isA<SignedOut>());
  });

  testWidgets('warns about unsent listings, and Back keeps them', (
    tester,
  ) async {
    setPhone(tester);
    await open(tester);
    await tapText(tester, ne.signOut);
    expect(find.text(ne.signOutConfirm), findsNothing);
    await tapText(tester, ne.actionBack);

    await tester.runAsync(
      () => app.container
          .read(postQueueProvider)
          .add('u1', unsentListing, app.picker.photo!),
    );
    await tapText(tester, ne.signOut);
    expect(find.text(ne.signOutConfirm), findsOneWidget);
    await tapText(tester, ne.actionBack);
    expect(app.session, isA<SignedIn>());

    await tapText(tester, ne.signOut);
    await tapText(tester, ne.signOut);
    expect(app.session, isA<SignedOut>());
  });

  for (final language in ['ne', 'en']) {
    testWidgets('is accessible and fits ($language)', (tester) async {
      setPhone(tester);
      await open(tester, role: 'consumer', language: language);
      await expectAccessible(tester);
      for (final scale in [1.0, 2.0]) {
        setPhone(tester, width: 320, textScale: scale);
        await tester.pump();
        expect(tester.takeException(), isNull);
        await tapText(tester, app.languageTexts.signOutEverywhere);
        await expectAccessible(tester);
        expect(tester.takeException(), isNull);
        await tapText(tester, app.languageTexts.actionBack);
      }
    });
  }
}
