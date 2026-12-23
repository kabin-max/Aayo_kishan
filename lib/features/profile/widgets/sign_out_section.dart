import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../../auth/state/session_controller.dart';
import '../../auth/widgets/inline_error.dart';
import 'confirm_dialog.dart';

/// Signs out here or on every phone. It depends on nothing else on the screen,
/// so someone who lost a phone can use it even while other requests fail.
class SignOutSection extends ConsumerStatefulWidget {
  const SignOutSection({super.key});

  @override
  ConsumerState<SignOutSection> createState() => _SignOutSectionState();
}

class _SignOutSectionState extends ConsumerState<SignOutSection> {
  bool _busyHere = false;
  bool _busyEverywhere = false;
  String? _error;

  bool get _busy => _busyHere || _busyEverywhere;

  /// Reads the phone itself: the state may not have caught up yet.
  Future<bool> _hasUnsent() async {
    final userId = ref.read(userIdProvider);
    if (userId == null) return false;
    try {
      return (await ref.read(postQueueProvider).entries(userId)).isNotEmpty;
    } on Exception {
      return true; // Cannot tell, so warn.
    }
  }

  Future<void> _signOut({required bool everywhere}) async {
    final l10n = context.l10n;
    final unsent = await _hasUnsent();
    if (!mounted) return;
    final label = everywhere ? l10n.signOutEverywhere : l10n.signOut;
    final notes = [
      if (everywhere) l10n.signOutEverywhereConfirm,
      if (unsent) l10n.signOutConfirm,
    ];
    final agreed = await confirm(
      context,
      title: '$label?',
      body: notes.isEmpty ? null : notes.join(' '),
      action: label,
      kind: KisanButtonKind.destructive,
    );
    if (!agreed || !mounted || _busy) return;
    setState(() {
      _busyHere = !everywhere;
      _busyEverywhere = everywhere;
      _error = null;
    });
    final session = ref.read(sessionProvider.notifier);
    try {
      await (everywhere ? session.signOutEverywhere() : session.signOut());
    } on Exception catch (error) {
      if (mounted) setState(() => _error = context.l10n.errorFrom(error));
    } finally {
      if (mounted) setState(() => _busyHere = _busyEverywhere = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.md,
      children: [
        KisanButton(
          kind: KisanButtonKind.destructive,
          icon: Icons.logout_rounded,
          label: l10n.signOut,
          busy: _busyHere,
          onPressed: _busy ? null : () => _signOut(everywhere: false),
        ),
        if (_error case final error?) InlineError(error),
        KisanButton(
          kind: KisanButtonKind.destructive,
          icon: Icons.phonelink_erase_rounded,
          label: l10n.signOutEverywhere,
          busy: _busyEverywhere,
          onPressed: _busy ? null : () => _signOut(everywhere: true),
        ),
      ],
    );
  }
}
