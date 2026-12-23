import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/initial_avatar.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../auth/widgets/phone_text.dart';
import '../data/profile.dart';

/// Who is signed in: first letter, name and phone number.
class IdentityCard extends StatelessWidget {
  const IdentityCard({super.key, required this.profile, this.role});

  final Profile profile;

  /// The role, when the header has no room for it.
  final Widget? role;

  @override
  Widget build(BuildContext context) => KisanCard(
    child: Row(
      spacing: Gap.lg,
      children: [
        InitialAvatar(name: profile.fullName, size: 64),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Gap.xs,
            children: [
              Text(
                profile.fullName,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              PhoneText(profile.phone),
              ?role,
            ],
          ),
        ),
      ],
    ),
  );
}
