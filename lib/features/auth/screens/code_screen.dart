import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_repository.dart';
import '../widgets/code_step.dart';

/// The second page of login: only the code from the SMS. The role and the
/// phone number stay on the page before; Back returns to them.
class CodeScreen extends StatelessWidget {
  const CodeScreen({super.key, required this.challenge});

  final CodeChallenge challenge;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    void back() => Navigator.of(context).pop();
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KisanHeader(
            title: l10n.codeTitle,
            onBack: back,
            backLabel: l10n.actionBack,
          ),
          const OfflineBanner(),
          Expanded(
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.lg,
                  vertical: Gap.xl,
                ),
                child: CodeStep(challenge: challenge, onChangePhone: back),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
