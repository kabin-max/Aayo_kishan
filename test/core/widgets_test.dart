import 'dart:io';

import 'package:aayo_kishan/core/theme/kisan_theme.dart';
import 'package:aayo_kishan/core/widgets/kisan_button.dart';
import 'package:aayo_kishan/core/widgets/number_stepper.dart';
import 'package:aayo_kishan/core/widgets/price_badge.dart';
import 'package:aayo_kishan/dev/widget_gallery.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _loadFonts() async {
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

Widget _host(Widget child) => MaterialApp(
  theme: buildKisanTheme(),
  home: Scaffold(body: Center(child: child)),
);

class _Gallery extends StatelessWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context) =>
      MaterialApp(theme: buildKisanTheme(), home: const WidgetGallery());
}

void main() {
  setUpAll(_loadFonts);

  // Tall enough that the lazy list builds every widget.
  void setPhone(WidgetTester tester, {double textScale = 1}) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 2400);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  testWidgets('shared widgets meet tap size, label and contrast rules', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    setPhone(tester);
    await tester.pumpWidget(const _Gallery());
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    handle.dispose();
  });

  testWidgets('nothing overflows on a small phone at 200% text', (
    tester,
  ) async {
    setPhone(tester, textScale: 2);
    await tester.pumpWidget(const _Gallery());
    expect(find.text('फेरि प्रयास गर्नुहोस्'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('stepper updates the price badge', (tester) async {
    setPhone(tester);
    await tester.pumpWidget(const _Gallery());
    expect(find.text('रु ८० / किलो'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump();
    expect(find.text('रु ८५ / किलो'), findsOneWidget);
  });

  testWidgets('stepper stops at its limits', (tester) async {
    final changes = <int>[];
    Widget stepper(int value) => _host(
      NumberStepper(
        label: 'kg',
        unit: 'kg',
        value: value,
        min: 1,
        max: 10,
        step: 5,
        format: (v) => '$v',
        decreaseLabel: 'less',
        increaseLabel: 'more',
        onChanged: changes.add,
      ),
    );
    await tester.pumpWidget(stepper(8));
    await tester.tap(find.byIcon(Icons.add_rounded));
    expect(changes, [10]);
    await tester.pumpWidget(stepper(10));
    await tester.tap(find.byIcon(Icons.add_rounded));
    expect(changes, [10]);
  });

  testWidgets('a busy button ignores taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _host(KisanButton(label: 'Post', busy: true, onPressed: () => taps++)),
    );
    await tester.tap(find.text('Post'));
    expect(taps, 0);
  });

  testWidgets('long prices stay whole in a narrow card at 200% text', (
    tester,
  ) async {
    setPhone(tester, textScale: 2);
    for (final price in [
      'रु १२० / किलो',
      'रु १२,५०० / किलो',
      'Rs 1,25,000 / kg',
    ]) {
      for (final large in [false, true]) {
        await tester.pumpWidget(
          _host(
            SizedBox(
              width: 156,
              child: PriceBadge(price: price, large: large),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        final text = find.text(price);
        final paragraph = tester.renderObject<RenderParagraph>(
          find.descendant(of: text, matching: find.byType(RichText)),
        );
        final line = paragraph.getMaxIntrinsicWidth(double.infinity);
        expect(paragraph.size.width, greaterThanOrEqualTo(line - 0.5));
        // FittedBox must also paint it inside the badge.
        final painted = MatrixUtils.transformRect(
          paragraph.getTransformTo(
            tester.renderObject(find.byType(PriceBadge)),
          ),
          Offset.zero & paragraph.size,
        );
        expect(painted.width, lessThanOrEqualTo(156));
      }
    }
  });

  testWidgets('holding the stepper reaches 500 kg quickly', (tester) async {
    var value = 1;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => NumberStepper(
            label: 'kg',
            unit: 'kg',
            value: value,
            max: 500,
            format: (v) => '$v',
            decreaseLabel: 'less',
            increaseLabel: 'more',
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    final hold = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.add_rounded)),
    );
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(value, 500);
    await hold.up();
    await tester.pump();

    // Releasing stops the change.
    final down = await tester.startGesture(
      tester.getCenter(find.byIcon(Icons.remove_rounded)),
    );
    await tester.pump(const Duration(seconds: 1));
    await down.up();
    await tester.pump();
    final stopped = value;
    expect(stopped, lessThan(500));
    await tester.pump(const Duration(seconds: 1));
    expect(value, stopped);
  });

  testWidgets('paired buttons stack only when text is large', (tester) async {
    const pair = KisanButtonPair(
      secondary: KisanButton(label: 'No', onPressed: null),
      primary: KisanButton(label: 'Yes', onPressed: null),
    );
    setPhone(tester);
    await tester.pumpWidget(_host(pair));
    expect(
      tester.getCenter(find.text('No')).dy,
      tester.getCenter(find.text('Yes')).dy,
    );
    setPhone(tester, textScale: 2);
    await tester.pumpWidget(_host(pair));
    expect(
      tester.getCenter(find.text('Yes')).dy,
      lessThan(tester.getCenter(find.text('No')).dy),
    );
  });
}
