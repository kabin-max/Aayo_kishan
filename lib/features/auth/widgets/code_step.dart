import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/format/numbers.dart';
import '../../../core/providers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';
import '../data/auth_repository.dart';
import '../state/session_controller.dart';
import 'code_field.dart';
import 'inline_error.dart';
import 'phone_text.dart';

/// The second half of login: the code from the SMS.
class CodeStep extends ConsumerStatefulWidget {
  const CodeStep({
    super.key,
    required this.challenge,
    required this.onChangePhone,
  });

  final CodeChallenge challenge;
  final VoidCallback onChangePhone;

  static const resendWait = Duration(seconds: 60);

  @override
  ConsumerState<CodeStep> createState() => _CodeStepState();
}

enum _Work { verify, resend }

class _CodeStepState extends ConsumerState<CodeStep> {
  final _code = TextEditingController();
  late CodeChallenge _challenge = widget.challenge;
  late DateTime _resendAt;
  Timer? _tick;
  _Work? _work;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startWait();
  }

  @override
  void dispose() {
    _tick?.cancel();
    _code.dispose();
    super.dispose();
  }

  DateTime get _now => ref.read(clockProvider)();

  int get _secondsLeft {
    final left = _resendAt.difference(_now).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  /// Compares with the clock, because timers stop while the user reads the SMS
  /// in another app.
  void _startWait() {
    _resendAt = _now.add(CodeStep.resendWait);
    _tick?.cancel();
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_secondsLeft == 0) timer.cancel();
      setState(() {});
    });
  }

  Future<void> _run(_Work work, Future<void> Function() action) async {
    if (_work != null) return;
    setState(() {
      _work = work;
      _error = null;
    });
    try {
      await action();
    } on Exception catch (error) {
      if (!mounted) return;
      if (error is ApiException && error.code == ErrorCode.invalidCode) {
        _code.clear();
      }
      _error = context.l10n.errorFrom(error);
    } finally {
      if (mounted) setState(() => _work = null);
    }
  }

  void _verify() {
    if (_code.text.length != CodeField.length) {
      setState(() => _error = context.l10n.codeIncomplete);
      return;
    }
    // The router leaves this screen when it worked.
    unawaited(
      _run(
        _Work.verify,
        () => ref
            .read(sessionProvider.notifier)
            .verify(_challenge, _code.text),
      ),
    );
  }

  void _resend() => unawaited(
    _run(_Work.resend, () async {
      final challenge = await ref
          .read(sessionProvider.notifier)
          .sendCode(_challenge.phone);
      if (!mounted) return;
      _challenge = challenge;
      _code.clear();
      _startWait();
    }),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final seconds = _secondsLeft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.lg,
      children: [
        KisanCard(
          tinted: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Gap.md,
            children: [
              Text(
                l10n.codeSentTo(formatPhone(_challenge.phone)),
                style: text.bodyLarge,
              ),
              KisanButton(
                kind: KisanButtonKind.secondary,
                icon: Icons.edit_rounded,
                label: l10n.changePhone,
                onPressed: _work == null ? widget.onChangePhone : null,
              ),
            ],
          ),
        ),
        CodeField(
          controller: _code,
          enabled: _work != _Work.verify,
          onSubmitted: _verify,
        ),
        Text(
          l10n.codeNewestOnly,
          style: text.bodySmall!.copyWith(color: KisanColors.inkSoft),
        ),
        if (_error case final error?) InlineError(error),
        KisanButton(
          label: l10n.verifyCode,
          busy: _work == _Work.verify,
          onPressed: _work == null ? _verify : null,
        ),
        KisanButton(
          kind: KisanButtonKind.secondary,
          label: seconds > 0
              ? l10n.resendCodeIn(formatNumber(seconds, nepali: l10n.isNepali))
              : l10n.resendCode,
          busy: _work == _Work.resend,
          onPressed: seconds == 0 && _work == null ? _resend : null,
        ),
      ],
    );
  }
}
