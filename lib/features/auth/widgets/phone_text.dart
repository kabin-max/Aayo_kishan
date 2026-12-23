import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/price_badge.dart';

/// `+9779841234567` as "+977 9841234567". Phone numbers keep Latin digits.
String formatPhone(String phone) =>
    phone.startsWith('+977') ? '+977 ${phone.substring(4)}' : phone;

/// A phone number on one line. It shrinks instead of breaking.
class PhoneText extends StatelessWidget {
  const PhoneText(this.phone, {super.key});

  final String phone;

  @override
  Widget build(BuildContext context) => AmountText(
    formatPhone(phone),
    style: NumberStyle.medium,
    color: KisanColors.inkSoft,
  );
}
