import 'package:material_ui/material_ui.dart';

import '../../../core/limits.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../l10n/l10n.dart';
import '../data/profile.dart';

/// The texts of name, district and municipality.
class ProfileFieldValues {
  ProfileFieldValues([Profile? profile])
    : name = TextEditingController(text: profile?.fullName),
      district = TextEditingController(text: profile?.district),
      municipality = TextEditingController(text: profile?.municipality);

  final TextEditingController name;
  final TextEditingController district;
  final TextEditingController municipality;

  /// Takes over newer values from the server, except where the user typed.
  void follow(Profile old, Profile next) {
    void update(TextEditingController field, String before, String after) {
      if (before != after && field.text == before) field.text = after;
    }

    update(name, old.fullName, next.fullName);
    update(district, old.district, next.district);
    update(municipality, old.municipality, next.municipality);
  }

  void dispose() {
    name.dispose();
    district.dispose();
    municipality.dispose();
  }
}

/// Name, district and municipality, for setup and the profile. Put it in a
/// [Form].
class ProfileFields extends StatelessWidget {
  const ProfileFields({super.key, required this.values, this.enabled = true});

  final ProfileFieldValues values;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.lg,
      children: [
        _field(
          context,
          l10n.fullNameLabel,
          values.name,
          autofill: AutofillHints.name,
        ),
        _field(context, l10n.districtLabel, values.district),
        _field(
          context,
          l10n.municipalityLabel,
          values.municipality,
          isLast: true,
        ),
      ],
    );
  }

  Widget _field(
    BuildContext context,
    String label,
    TextEditingController controller, {
    String? autofill,
    bool isLast = false,
  }) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        ExcludeSemantics(
          child: Text(label, style: Theme.of(context).textTheme.labelMedium),
        ),
        Semantics(
          label: label,
          child: TextFormField(
            controller: controller,
            enabled: enabled,
            textCapitalization: TextCapitalization.words,
            textInputAction: isLast
                ? TextInputAction.done
                : TextInputAction.next,
            autofillHints: autofill == null ? null : [autofill],
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (value) {
              final text = value ?? '';
              if (text.trim().isEmpty) return l10n.fieldRequired;
              return Limits.isName(text) ? null : l10n.nameTooLong;
            },
          ),
        ),
      ],
    );
  }
}
