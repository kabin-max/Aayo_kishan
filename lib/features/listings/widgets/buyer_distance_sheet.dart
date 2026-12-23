import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device/coarse_location.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';
import '../../auth/widgets/inline_error.dart';
import '../state/browse_filters.dart';
import 'buyer_format.dart';

/// Lets the buyer choose how far away the produce may be.
Future<void> showDistanceSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _DistanceSheet(),
    );

class _DistanceSheet extends ConsumerStatefulWidget {
  const _DistanceSheet();

  @override
  ConsumerState<_DistanceSheet> createState() => _DistanceSheetState();
}

class _DistanceSheetState extends ConsumerState<_DistanceSheet> {
  static const _choices = [null, 5, 10, 25, 50];

  /// The distance waiting for the phone's location.
  int? _locating;
  String? _error;

  Future<void> _choose(int? radiusKm) async {
    if (_locating != null) return;
    final filters = ref.read(browseFiltersProvider.notifier);
    if (radiusKm == null) {
      filters.showEverywhere();
      Navigator.pop(context);
      return;
    }
    setState(() {
      _locating = radiusKm;
      _error = null;
    });
    try {
      await filters.showNearby(radiusKm: radiusKm);
      if (mounted) Navigator.pop(context);
    } on LocationException catch (error) {
      if (!mounted) return;
      final l10n = context.l10n;
      setState(() {
        _locating = null;
        _error = error.problem == LocationProblem.denied
            ? l10n.browseLocationDenied
            : l10n.errorFrom(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final current = ref.watch(browseFiltersProvider.select((f) => f.radiusKm));
    return SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.lg),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.md,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.browseDistanceTitle, style: text.headlineSmall),
            ),
            Text(
              l10n.browseDistanceNote,
              style: text.bodyMedium!.copyWith(color: KisanColors.inkSoft),
            ),
            if (_error case final error?) InlineError(error),
            for (final km in _choices)
              Semantics(
                button: true,
                selected: km == current,
                child: KisanCard(
                  radius: Corner.control,
                  selected: km == current,
                  onTap: () => _choose(km),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          km == null
                              ? l10n.anyDistance
                              : l10n.withinKm(l10n.number(km)),
                          style: text.labelLarge,
                        ),
                      ),
                      if (km != null && km == _locating)
                        SizedBox.square(
                          dimension: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 3,
                            semanticsLabel: l10n.loading,
                          ),
                        )
                      else if (km == current)
                        const Icon(
                          Icons.check_rounded,
                          size: 20,
                          color: KisanColors.sindoor,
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
}
