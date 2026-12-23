import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app/screens.dart';
import 'core/background_work.dart';
import 'core/router/router.dart';
import 'core/theme/kisan_theme.dart';
import 'features/profile/state/locale_controller.dart';
import 'l10n/l10n.dart';

void main() => runApp(const ProviderScope(child: KisanApp()));

class KisanApp extends ConsumerWidget {
  const KisanApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(backgroundWorkProvider);
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l10n.appName,
      debugShowCheckedModeBanner: false,
      theme: buildKisanTheme(),
      locale: ref.watch(localeProvider),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: kisanLocalizationsDelegates,
      routerConfig: ref.watch(routerProvider(kisanScreens)),
    );
  }
}
