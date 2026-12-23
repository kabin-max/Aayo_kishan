import 'package:cupertino_ui/cupertino_ui.dart'
    show CupertinoPageTransitionsBuilder;
import 'package:material_ui/material_ui.dart';

import 'kisan_colors.dart';

/// Spacing scale in dp.
abstract final class Gap {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16; // page margin
  static const double xl = 24;
  static const double section = 32;
}

abstract final class Corner {
  static const tile = BorderRadius.all(Radius.circular(8));
  static const control = BorderRadius.all(Radius.circular(12));
  static const card = BorderRadius.all(Radius.circular(16));
  static const pill = BorderRadius.all(Radius.circular(999));
}

/// Smallest sizes for anything tappable.
abstract final class TapSize {
  static const double min = 48;
  static const double button = 52;
}

abstract final class Motion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 220);
  static const curve = Cubic(0.2, 0, 0, 1);
}

const kisanBorder = BorderSide(color: KisanColors.line, width: 1.5);
const kisanSelectedBorder = BorderSide(color: KisanColors.sindoor, width: 2);

const _font = 'Mukta';

TextStyle _style(double size, double lineHeight, FontWeight weight) =>
    TextStyle(
      fontFamily: _font,
      fontSize: size,
      height: lineHeight / size,
      fontWeight: weight,
      color: KisanColors.ink,
    );

final _textTheme = TextTheme(
  displaySmall: _style(28, 38, FontWeight.w700), // welcome headline
  headlineMedium: _style(24, 34, FontWeight.w700), // tab titles
  headlineSmall: _style(20, 30, FontWeight.w700), // titles beside Back
  titleLarge: _style(18, 27, FontWeight.w600), // names on cards
  bodyLarge: _style(16, 25, FontWeight.w500),
  bodyMedium: _style(16, 25, FontWeight.w400),
  labelLarge: _style(16, 23, FontWeight.w600), // buttons
  labelMedium: _style(15, 22, FontWeight.w600), // field labels, chips
  // The design draws these at 12, which is too small to read in sunlight.
  labelSmall: _style(14, 20, FontWeight.w600), // status, tabs, side notes
  bodySmall: _style(14, 20, FontWeight.w500),
);

/// Prices, weights, phone numbers and codes. JetBrains Mono has no Devanagari
/// digits, so those come from Mukta.
abstract final class NumberStyle {
  static const _base = TextStyle(
    fontFamily: 'JetBrainsMono',
    fontFamilyFallback: [_font],
    fontWeight: FontWeight.w700,
    fontFeatures: [FontFeature.tabularFigures()],
    color: KisanColors.ink,
  );
  static final small = _base.copyWith(fontSize: 14, height: 20 / 14);
  static final medium = _base.copyWith(fontSize: 16, height: 24 / 16);
  static final large = _base.copyWith(fontSize: 20, height: 30 / 20);
  static final total = _base.copyWith(fontSize: 24, height: 34 / 24);
}

/// A short slide and fade. The platform's own takes about twice as long.
class _FadeForward extends PageTransitionsBuilder {
  const _FadeForward();

  @override
  Duration get transitionDuration => Motion.normal;

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final eased = animation.drive(CurveTween(curve: Motion.curve));
    return FadeTransition(
      opacity: eased,
      child: SlideTransition(
        position: eased.drive(
          Tween(begin: const Offset(0.06, 0), end: Offset.zero),
        ),
        child: child,
      ),
    );
  }
}

/// Keeps the iPhone's swipe to go back.
class _SwipeBack extends CupertinoPageTransitionsBuilder {
  const _SwipeBack();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 250);
}

ThemeData buildKisanTheme() {
  const scheme = ColorScheme.light(
    primary: KisanColors.sindoor,
    onPrimary: KisanColors.onSindoor,
    primaryContainer: KisanColors.tint,
    onPrimaryContainer: KisanColors.ink,
    secondary: KisanColors.sindoor,
    onSecondary: KisanColors.onSindoor,
    surface: KisanColors.limestone,
    onSurface: KisanColors.ink,
    onSurfaceVariant: KisanColors.inkSoft,
    surfaceContainerLowest: KisanColors.card,
    surfaceContainerLow: KisanColors.tint,
    surfaceContainer: KisanColors.card,
    surfaceContainerHigh: KisanColors.card,
    surfaceContainerHighest: KisanColors.tintStrong,
    error: KisanColors.error,
    onError: KisanColors.onSindoor,
    outline: KisanColors.lineStrong,
    outlineVariant: KisanColors.line,
  );

  OutlineInputBorder border(Color color, [double width = 1.5]) =>
      OutlineInputBorder(
        borderRadius: Corner.control,
        borderSide: BorderSide(color: color, width: width),
      );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: KisanColors.limestone,
    fontFamily: _font,
    textTheme: _textTheme,
    // Keeps sizes the same on every platform.
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: _FadeForward(),
        TargetPlatform.iOS: _SwipeBack(),
      },
    ),
    dividerTheme: const DividerThemeData(
      color: KisanColors.line,
      thickness: 1.5,
      space: 1.5,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: KisanColors.card,
      constraints: const BoxConstraints(minHeight: TapSize.button),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: Gap.lg,
        vertical: Gap.md,
      ),
      prefixIconColor: KisanColors.inkSoft,
      hintStyle: _textTheme.bodyMedium!.copyWith(color: KisanColors.inkSoft),
      errorStyle: _textTheme.bodySmall!.copyWith(color: KisanColors.error),
      errorMaxLines: 3,
      enabledBorder: border(KisanColors.lineStrong),
      focusedBorder: border(KisanColors.sindoor, 2),
      errorBorder: border(KisanColors.error),
      focusedErrorBorder: border(KisanColors.error, 2),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: KisanColors.card,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: Corner.card,
        side: kisanBorder,
      ),
      titleTextStyle: _textTheme.headlineSmall,
      contentTextStyle: _textTheme.bodyMedium,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: KisanColors.limestone,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        side: kisanBorder,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: KisanColors.ink,
      behavior: SnackBarBehavior.floating,
      elevation: 0,
      shape: const RoundedRectangleBorder(borderRadius: Corner.control),
      contentTextStyle: _textTheme.bodyLarge!.copyWith(
        color: KisanColors.limestone,
      ),
    ),
  );
}
