import 'package:material_ui/material_ui.dart';

import '../core/format/numbers.dart';
import '../core/theme/kisan_colors.dart';
import '../core/theme/kisan_theme.dart';
import '../core/widgets/initial_avatar.dart';
import '../core/widgets/kisan_button.dart';
import '../core/widgets/kisan_card.dart';
import '../core/widgets/kisan_header.dart';
import '../core/widgets/kisan_icon.dart';
import '../core/widgets/kisan_nav_bar.dart';
import '../core/widgets/number_stepper.dart';
import '../core/widgets/price_badge.dart';
import '../core/widgets/skeleton.dart';
import '../core/widgets/state_message.dart';
import '../core/widgets/status_pill.dart';

/// Every shared widget on one page, for tests and for checking the look. It is
/// not part of the app, so its sample text is not localised.
class WidgetGallery extends StatefulWidget {
  const WidgetGallery({super.key});

  @override
  State<WidgetGallery> createState() => _WidgetGalleryState();
}

class _WidgetGalleryState extends State<WidgetGallery> {
  int _price = 80;
  int _tab = 1;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final price = formatRupees(_price, nepali: true);
    return Scaffold(
      body: Column(
        children: [
          KisanHeader(
            title: 'ताजा गोलभेँडा',
            subtitle: 'पाँचखाल - ४',
            onBack: () {},
            backLabel: 'फर्कनुहोस्',
            trailing: KisanIconButton(
              icon: Icons.flag_outlined,
              label: 'उजुरी',
              onPressed: () {},
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(Gap.lg),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: Gap.lg,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: PriceBadge(price: '$price / किलो', large: true),
                    ),
                    KisanCard(
                      child: Row(
                        spacing: Gap.md,
                        children: [
                          const InitialAvatar(name: 'राम बहादुर'),
                          Expanded(
                            child: Text('राम बहादुर', style: text.titleLarge),
                          ),
                          const KisanIcon('tomato', color: KisanColors.sindoor),
                        ],
                      ),
                    ),
                    KisanCard(
                      selected: true,
                      onTap: () {},
                      child: Text('किसान', style: text.titleLarge),
                    ),
                    NumberStepper(
                      label: 'मूल्य',
                      unit: 'रु',
                      value: _price,
                      step: 5,
                      min: 5,
                      valueColor: KisanColors.sindoor,
                      format: (v) => formatNumber(v, nepali: true),
                      decreaseLabel: 'मूल्य घटाउनुहोस्',
                      increaseLabel: 'मूल्य बढाउनुहोस्',
                      onChanged: (v) => setState(() => _price = v),
                    ),
                    const Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.sm,
                      children: [
                        StatusPill(label: 'पर्खाइमा', tone: StatusTone.waiting),
                        StatusPill(label: 'स्वीकृत', tone: StatusTone.good),
                        StatusPill(label: 'पूरा भयो', tone: StatusTone.neutral),
                        StatusPill(label: 'अस्वीकृत', tone: StatusTone.bad),
                      ],
                    ),
                    TextFormField(initialValue: 'पाँचखाल'),
                    KisanButtonPair(
                      secondary: KisanButton(
                        label: 'अस्वीकार',
                        kind: KisanButtonKind.secondary,
                        onPressed: () {},
                      ),
                      primary: KisanButton(label: 'स्वीकार', onPressed: () {}),
                    ),
                    KisanButton(
                      label: 'पूरा भयो',
                      icon: Icons.check_circle_outline_rounded,
                      kind: KisanButtonKind.success,
                      onPressed: () {},
                    ),
                    KisanButton(
                      label: 'लगआउट',
                      icon: Icons.logout_rounded,
                      kind: KisanButtonKind.destructive,
                      onPressed: () {},
                    ),
                    const KisanButton(
                      label: 'पोस्ट गर्नुहोस्',
                      onPressed: null,
                    ),
                    const Skeleton(height: 48),
                    StateMessage(
                      icon: Icons.wifi_off_rounded,
                      title: 'इन्टरनेट छैन',
                      body: 'जडान जाँचेर फेरि प्रयास गर्नुहोस्।',
                      actionLabel: 'फेरि प्रयास गर्नुहोस्',
                      onAction: () {},
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: KisanNavBar(
        current: _tab,
        onSelect: (index) => setState(() => _tab = index),
        tabs: const [
          KisanTab(
            icon: Icons.inventory_2_outlined,
            selectedIcon: Icons.inventory_2_rounded,
            label: 'मेरो उपज',
          ),
          KisanTab(
            icon: Icons.notifications_outlined,
            selectedIcon: Icons.notifications_rounded,
            label: 'मागहरू',
            count: 2,
            countLabel: '२',
          ),
          KisanTab(
            icon: Icons.person_outline_rounded,
            selectedIcon: Icons.person_rounded,
            label: 'प्रोफाइल',
          ),
        ],
      ),
    );
  }
}
