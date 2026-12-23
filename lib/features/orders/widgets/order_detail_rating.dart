import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/numbers.dart';
import '../../../core/limits.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';
import '../../auth/widgets/inline_error.dart';
import '../data/order.dart';
import '../state/order_actions.dart';

/// The buyer rates the farmer once, after the order is completed.
class OrderDetailRating extends ConsumerStatefulWidget {
  const OrderDetailRating({super.key, required this.order});

  final Order order;

  @override
  ConsumerState<OrderDetailRating> createState() => _OrderDetailRatingState();
}

class _OrderDetailRatingState extends ConsumerState<OrderDetailRating> {
  final _comment = TextEditingController();
  int _rating = 0;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final comment = _comment.text.trim();
    if (comment.isNotEmpty && !Limits.isText(comment)) {
      setState(() => _error = context.l10n.textTooLong);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(orderActionsProvider.notifier)
          .review(widget.order, _rating, comment: comment);
    } on Exception catch (error) {
      if (mounted) setState(() => _error = context.l10n.errorFrom(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    if (widget.order.reviewed) {
      return KisanCard(
        child: Semantics(
          liveRegion: true,
          child: Row(
            spacing: Gap.md,
            children: [
              const Icon(
                Icons.check_circle_rounded,
                color: KisanColors.success,
              ),
              Expanded(child: Text(l10n.reviewSent, style: text.titleLarge)),
            ],
          ),
        ),
      );
    }
    return KisanCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.md,
        children: [
          Text(l10n.rateFarmer, style: text.labelMedium),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [for (var star = 1; star <= 5; star++) _star(star)],
          ),
          TextField(
            controller: _comment,
            enabled: !_busy,
            minLines: 2,
            maxLines: 4,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(hintText: l10n.commentHint),
          ),
          if (_error case final error?) InlineError(error),
          KisanButton(
            label: l10n.sendReview,
            busy: _busy,
            onPressed: _rating == 0 ? null : _send,
          ),
        ],
      ),
    );
  }

  Widget _star(int star) {
    final l10n = context.l10n;
    final isOn = star <= _rating;
    return Semantics(
      selected: star == _rating,
      child: IconButton(
        onPressed: _busy ? null : () => setState(() => _rating = star),
        constraints: const BoxConstraints.tightFor(
          width: TapSize.min,
          height: TapSize.min,
        ),
        padding: EdgeInsets.zero,
        icon: Icon(
          isOn ? Icons.star_rounded : Icons.star_outline_rounded,
          size: 32,
          color: isOn ? KisanColors.warning : KisanColors.lineStrong,
          semanticLabel: l10n.ratingStars(
            formatNumber(star, nepali: l10n.isNepali),
          ),
        ),
      ),
    );
  }
}
