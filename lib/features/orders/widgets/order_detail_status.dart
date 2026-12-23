import 'package:material_ui/material_ui.dart';

import '../../../core/format/bikram_sambat.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../data/order.dart';

StatusTone orderTone(OrderStatus status) => switch (status) {
  OrderStatus.requested => StatusTone.waiting,
  OrderStatus.accepted || OrderStatus.completed => StatusTone.good,
  OrderStatus.declined => StatusTone.bad,
  OrderStatus.expired || OrderStatus.cancelled => StatusTone.neutral,
};

/// Day and time in Nepal, such as "Thu, Dec 24, 8:45 AM" (BS in Nepali).
String formatOrderTime(DateTime time, AppLocalizations l10n) {
  final nepal = time.toUtc().add(const Duration(hours: 5, minutes: 45));
  return formatNepalDateTime(
    nepal,
    nepali: l10n.isNepali,
    localeName: l10n.localeName,
  );
}

/// The steps of an order: requested, accepted, completed. An order that ended
/// early shows how it ended instead.
class OrderDetailStatus extends StatelessWidget {
  const OrderDetailStatus({
    super.key,
    required this.status,
    required this.showPill,
    this.note,
  });

  final OrderStatus status;

  /// When the header has no room for the pill.
  final bool showPill;

  /// Until when the farmer can answer.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final accepted =
        status == OrderStatus.accepted || status == OrderStatus.completed;
    final endedEarly = const {
      OrderStatus.declined,
      OrderStatus.expired,
      OrderStatus.cancelled,
    }.contains(status);
    return KisanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          Text(l10n.orderStatusTitle, style: text.labelMedium),
          if (showPill)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: StatusPill(
                label: l10n.orderStatus(status),
                tone: orderTone(status),
              ),
            ),
          // The pill already says the status to screen readers.
          ExcludeSemantics(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Gap.sm,
              children: [
                _Step(label: l10n.stepRequested, state: _StepState.done),
                if (endedEarly)
                  _Step(
                    label: l10n.orderStatus(status),
                    state: _StepState.ended,
                  )
                else ...[
                  _Step(
                    label: l10n.statusAccepted,
                    state: accepted ? _StepState.done : _StepState.ahead,
                  ),
                  _Step(
                    label: l10n.statusCompleted,
                    state: status == OrderStatus.completed
                        ? _StepState.done
                        : _StepState.ahead,
                  ),
                ],
              ],
            ),
          ),
          if (note case final note?) Text(note, style: text.bodyMedium),
        ],
      ),
    );
  }
}

enum _StepState { done, ahead, ended }

class _Step extends StatelessWidget {
  const _Step({required this.label, required this.state});

  final String label;
  final _StepState state;

  @override
  Widget build(BuildContext context) {
    final (background, foreground, icon) = switch (state) {
      _StepState.done => (
        KisanColors.success,
        KisanColors.onSindoor,
        Icons.check_rounded,
      ),
      _StepState.ahead => (
        KisanColors.tintStrong,
        KisanColors.inkSoft,
        Icons.more_horiz_rounded,
      ),
      _StepState.ended => (
        KisanColors.errorTint,
        KisanColors.onErrorTint,
        Icons.close_rounded,
      ),
    };
    return Expanded(
      child: Column(
        spacing: Gap.xs,
        children: [
          AnimatedContainer(
            duration: Motion.normal,
            curve: Motion.curve,
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: background,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 18, color: foreground),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall!.copyWith(
              color: state == _StepState.ahead
                  ? KisanColors.inkSoft
                  : KisanColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
