import 'package:material_ui/material_ui.dart';

import '../core/theme/kisan_colors.dart';
import '../l10n/l10n.dart';

/// Shown for a moment at the start, while the saved sign-in is read.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: CircularProgressIndicator(
        color: KisanColors.sindoor,
        semanticsLabel: context.l10n.loading,
      ),
    ),
  );
}
