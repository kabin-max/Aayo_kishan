import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_repository.dart';
import '../data/phone_number.dart';
import '../state/session.dart';
import '../state/session_controller.dart';
import '../widgets/brand_bar.dart';
import '../widgets/code_step.dart';
import '../widgets/inline_error.dart';
import '../widgets/role_picker.dart';

/// Login. It grows: role and phone first, then the code from the SMS.
class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final _phone = TextEditingController();
  CodeChallenge? _challenge;
  bool _sending = false;
  bool _phoneInvalid = false;
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_sending) return;
    final phone = normalizePhone(_phone.text);
    setState(() {
      _phoneInvalid = phone == null;
      _error = null;
      _sending = phone != null;
    });
    if (phone == null) return;
    try {
      final challenge = await ref
          .read(sessionProvider.notifier)
          .sendCode(phone);
      if (mounted) setState(() => _challenge = challenge);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = context.l10n.errorFrom(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final session = ref.watch(sessionProvider);
    final expired = session is SignedOut && session.expired;
    final challenge = _challenge;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const OfflineBanner(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: Gap.lg,
                  vertical: Gap.xl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Gap.xl,
                  children: [
                    const BrandBar(),
                    if (expired) InlineError(l10n.sessionExpired),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: Gap.sm,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.welcomeTitle,
                            style: text.displaySmall,
                          ),
                        ),
                        Text(
                          l10n.welcomeBody,
                          style: text.bodyMedium!.copyWith(
                            color: KisanColors.inkSoft,
                          ),
                        ),
                      ],
                    ),
                    RolePicker(note: l10n.roleNewOnly),
                    if (challenge == null)
                      ..._phoneStep(l10n)
                    else
                      CodeStep(
                        challenge: challenge,
                        onChangePhone: () => setState(() => _challenge = null),
                      ),
                    Text(
                      l10n.phonePrivacy,
                      textAlign: TextAlign.center,
                      style: text.bodySmall!.copyWith(
                        color: KisanColors.inkSoft,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _phoneStep(AppLocalizations l10n) => [
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        ExcludeSemantics(
          child: Text(
            l10n.phoneLabel,
            style: Theme.of(context).textTheme.labelMedium,
          ),
        ),
        Semantics(
          label: l10n.phoneLabel,
          child: TextField(
            controller: _phone,
            enabled: !_sending,
            style: NumberStyle.medium,
            keyboardType: TextInputType.phone,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.telephoneNumber],
            decoration: InputDecoration(
              prefixIcon: const Icon(Icons.phone_rounded, size: 20),
              hintText: '98XXXXXXXX',
              errorText: _phoneInvalid ? l10n.phoneInvalid : null,
            ),
            onChanged: (_) {
              if (_phoneInvalid) setState(() => _phoneInvalid = false);
            },
            onSubmitted: (_) => _sendCode(),
          ),
        ),
      ],
    ),
    if (_error case final error?) InlineError(error),
    KisanButton(label: l10n.sendCode, busy: _sending, onPressed: _sendCode),
  ];
}
