import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../../auth/state/session_controller.dart';
import '../../auth/widgets/inline_error.dart';
import '../data/profile.dart';
import '../widgets/identity_card.dart';
import '../widgets/language_choice.dart';
import '../widgets/profile_fields.dart';
import '../widgets/sign_out_section.dart';

/// The last tab of both roles. The profile is already on the phone, so there
/// is nothing to load.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _form = GlobalKey<FormState>();
  late final ProfileFieldValues _values;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _values = ProfileFieldValues(ref.read(sessionProvider).profile);
  }

  @override
  void dispose() {
    _values.dispose();
    super.dispose();
  }

  Future<void> _save(Profile profile) async {
    if (_saving || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    String? changed(TextEditingController field, String saved) {
      final text = field.text.trim();
      return text == saved ? null : text;
    }

    final name = changed(_values.name, profile.fullName);
    final district = changed(_values.district, profile.district);
    final municipality = changed(_values.municipality, profile.municipality);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if ([name, district, municipality].nonNulls.isNotEmpty) {
        await ref
            .read(sessionProvider.notifier)
            .updateProfile(
              fullName: name,
              district: district,
              municipality: municipality,
            );
      }
      if (!mounted) return;
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.profileSaved)));
    } on Exception catch (error) {
      if (mounted) setState(() => _error = context.l10n.errorFrom(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider.select((s) => s.profile), (old, next) {
      if (old != null && next != null) _values.follow(old, next);
    });
    final profile = ref.watch(sessionProvider.select((s) => s.profile));
    // For the moment between signing out and leaving this screen.
    if (profile == null) return const Scaffold();

    final l10n = context.l10n;
    final role = StatusPill(
      tone: StatusTone.neutral,
      label: profile.role == UserRole.farmer
          ? l10n.roleFarmerName
          : l10n.roleConsumerName,
    );
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 12;
    return Scaffold(
      body: Column(
        children: [
          KisanHeader(
            title: l10n.profileTitle,
            trailing: isLarge ? null : role,
          ),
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
                  IdentityCard(profile: profile, role: isLarge ? role : null),
                  Form(
                    key: _form,
                    child: ProfileFields(values: _values, enabled: !_saving),
                  ),
                  const LanguageChoice(),
                  if (_error case final error?) InlineError(error),
                  KisanButton(
                    label: l10n.actionSave,
                    busy: _saving,
                    onPressed: () => _save(profile),
                  ),
                  const SignOutSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
