import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../../profile/widgets/profile_fields.dart';
import '../state/session_controller.dart';
import '../widgets/brand_bar.dart';
import '../widgets/inline_error.dart';
import '../widgets/role_picker.dart';

/// Role, name and place, right after the first sign in.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  final _form = GlobalKey<FormState>();
  final _values = ProfileFieldValues();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _values.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_busy) return;
    final role = ref.read(chosenRoleProvider);
    final isValid = _form.currentState!.validate();
    setState(() {
      _error = role == null ? context.l10n.roleMissing : null;
      _busy = role != null && isValid;
    });
    if (role == null || !isValid) return;
    final chosen = ref.read(chosenRoleProvider.notifier);
    try {
      await ref
          .read(sessionProvider.notifier)
          .createProfile(
            role: role,
            fullName: _values.name.text,
            district: _values.district.text,
            municipality: _values.municipality.text,
          );
      // The next person on this phone chooses again.
      chosen.choose(null);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = context.l10n.errorFrom(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: Gap.xl,
                    children: [
                      const BrandBar(),
                      Semantics(
                        header: true,
                        child: Text(
                          l10n.setupTitle,
                          style: Theme.of(context).textTheme.displaySmall,
                        ),
                      ),
                      RolePicker(note: l10n.roleFixed, enabled: !_busy),
                      ProfileFields(values: _values, enabled: !_busy),
                      if (_error case final error?) InlineError(error),
                      KisanButton(
                        label: l10n.actionContinue,
                        busy: _busy,
                        onPressed: _create,
                      ),
                      // The way out after signing in with a wrong number.
                      KisanButton(
                        kind: KisanButtonKind.secondary,
                        label: l10n.changePhone,
                        onPressed: _busy
                            ? null
                            : () =>
                                  ref.read(sessionProvider.notifier).signOut(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
