import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../state/listing_draft_controller.dart';
import 'farmer_parts.dart';

/// Marks the exact pickup point where the farmer stands, by itself when the
/// form opens. Optional: the municipality and district are enough to post.
class FarmerPickupPoint extends ConsumerStatefulWidget {
  const FarmerPickupPoint({
    super.key,
    required this.marked,
    required this.locatesItself,
  });

  final bool marked;
  final bool locatesItself;

  @override
  ConsumerState<FarmerPickupPoint> createState() => _FarmerPickupPointState();
}

class _FarmerPickupPointState extends ConsumerState<FarmerPickupPoint> {
  bool _busy = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    if (!widget.marked && widget.locatesItself) {
      unawaited(Future.microtask(_mark));
    }
  }

  void _remove() =>
      ref.read(listingDraftProvider.notifier).removeLocation().ignore();

  Future<void> _mark() async {
    if (!mounted || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(listingDraftProvider.notifier).addLocation();
    } on Exception catch (error) {
      _error = error;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        const SizedBox(height: Gap.xs),
        Text(l10n.pickupLabel, style: text.labelMedium),
        if (_busy)
          Semantics(
            liveRegion: true,
            child: Text(l10n.locationFinding, style: text.bodyLarge),
          )
        else if (widget.marked)
          Semantics(
            liveRegion: true,
            child: Row(
              spacing: Gap.sm,
              children: [
                const Icon(
                  Icons.check_circle_rounded,
                  size: 24,
                  color: KisanColors.success,
                ),
                Expanded(
                  child: Text(l10n.locationAdded, style: text.bodyLarge),
                ),
              ],
            ),
          ),
        KisanButton(
          label: widget.marked ? l10n.locationAgain : l10n.useMyLocation,
          icon: Icons.my_location_rounded,
          kind: KisanButtonKind.secondary,
          busy: _busy,
          onPressed: _mark,
        ),
        if (widget.marked && !_busy)
          KisanButton(
            label: l10n.locationRemove,
            kind: KisanButtonKind.secondary,
            onPressed: _remove,
          ),
        if (_error != null) ProblemText(l10n.errorFrom(_error!)),
        Text(
          l10n.locationPrivacy,
          style: text.bodySmall!.copyWith(color: KisanColors.inkSoft),
        ),
      ],
    );
  }
}
