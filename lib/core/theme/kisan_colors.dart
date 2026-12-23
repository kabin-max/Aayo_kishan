import 'package:material_ui/material_ui.dart';

/// The palette of the approved Stitch design, "Sunlit Limestone & Sindoor".
/// [sindoor] marks what can be tapped and prices. Green, amber and red are
/// only for order states and warnings.
abstract final class KisanColors {
  static const sindoor = Color(0xFF9B2F00);
  static const sindoorPressed = Color(0xFFC2410C);
  static const onSindoor = Color(0xFFFFFFFF);

  static const limestone = Color(0xFFFFF8F6); // screen background
  static const card = Color(0xFFFFFFFF);
  static const tint = Color(0xFFFFF1ED); // selected and summary boxes
  static const tintStrong = Color(0xFFFFE9E3);
  static const skeleton = Color(0xFFEED5CD);

  static const ink = Color(0xFF261814);
  static const inkSoft = Color(0xFF59413A);
  static const line = Color(0xFFE1BFB5); // card borders
  static const lineStrong = Color(0xFF8D7168); // field borders

  static const success = Color(0xFF15803D);
  static const successTint = Color(0xFFDCFCE7);
  static const onSuccessTint = Color(0xFF14532D);
  static const warning = Color(0xFFB45309);
  static const warningTint = Color(0xFFFEF3C7);
  static const onWarningTint = Color(0xFF78350F);
  static const error = Color(0xFFBA1A1A);
  static const errorTint = Color(0xFFFFDAD6);
  static const onErrorTint = Color(0xFF93000A);
}
