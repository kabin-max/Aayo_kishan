import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/kisan_icon.dart';
import '../../../l10n/l10n.dart';
import '../../profile/data/profile.dart';

/// The role tapped on the welcome screen, so setup can start with it. Nothing
/// is chosen for the user, because a role cannot be changed later.
final chosenRoleProvider = NotifierProvider<ChosenRole, UserRole?>(
  ChosenRole.new,
);

class ChosenRole extends Notifier<UserRole?> {
  @override
  UserRole? build() => null;

  void choose(UserRole? role) => state = role;
}

/// Sell or buy, as two cards. They stack when the text is large.
class RolePicker extends ConsumerWidget {
  const RolePicker({super.key, required this.note, this.enabled = true});

  /// Under the cards, for example that the role is fixed.
  final String note;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final chosen = ref.watch(chosenRoleProvider);
    Widget card(UserRole role) => _RoleCard(
      icon: role == UserRole.farmer ? 'role_farmer' : 'role_consumer',
      name: role == UserRole.farmer
          ? l10n.roleFarmerName
          : l10n.roleConsumerName,
      action: role == UserRole.farmer ? l10n.roleFarmer : l10n.roleConsumer,
      selected: role == chosen,
      onTap: enabled
          ? () => ref.read(chosenRoleProvider.notifier).choose(role)
          : null,
    );
    final farmer = card(UserRole.farmer);
    final consumer = card(UserRole.consumer);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        Text(l10n.chooseRole, style: text.labelMedium),
        if (MediaQuery.textScalerOf(context).scale(10) > 12) ...[
          farmer,
          consumer,
        ] else
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gap.md,
              children: [
                Expanded(child: farmer),
                Expanded(child: consumer),
              ],
            ),
          ),
        Text(note, style: text.bodySmall!.copyWith(color: KisanColors.inkSoft)),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.icon,
    required this.name,
    required this.action,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String name;
  final String action;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: KisanCard(
          selected: selected,
          padding: const EdgeInsets.all(Gap.md),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  KisanIcon(
                    icon,
                    color: selected ? KisanColors.sindoor : KisanColors.inkSoft,
                  ),
                  // Colour alone would not show the choice.
                  if (selected)
                    const Icon(
                      Icons.check_circle_rounded,
                      size: 24,
                      color: KisanColors.sindoor,
                    ),
                ],
              ),
              const SizedBox(height: Gap.sm),
              Text(name, style: text.titleLarge),
              Text(
                action,
                style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
