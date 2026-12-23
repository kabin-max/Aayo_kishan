import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/device/photo_picker.dart';
import '../../../core/format/numbers.dart';
import '../../../core/providers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';
import '../state/listing_draft.dart';
import '../state/listing_draft_controller.dart';
import '../state/produce_types.dart';
import 'farmer_amount_field.dart';
import 'farmer_parts.dart';
import 'farmer_photo_field.dart';
import 'farmer_pickup_point.dart';
import 'farmer_place_date.dart';
import 'farmer_produce_grid.dart';

/// The parts of the form from top to bottom, with what can be wrong in each.
enum FarmerField {
  photo({DraftProblem.photo}),
  produce({DraftProblem.produce}),
  quantity({DraftProblem.quantity, DraftProblem.quantityTooHigh}),
  price({DraftProblem.price, DraftProblem.priceTooHigh}),
  placeAndDate({
    DraftProblem.date,
    DraftProblem.dateTooFar,
    DraftProblem.place,
    DraftProblem.placeTooLong,
  });

  const FarmerField(this.problems);

  final Set<DraftProblem> problems;
}

/// The Add produce form. Every change is saved at once in the draft.
class FarmerForm extends ConsumerWidget {
  const FarmerForm({
    super.key,
    required this.draft,
    required this.fields,
    required this.showProblems,
    required this.photoBusy,
    required this.photoError,
    required this.onPhoto,
  });

  /// Shown, and posted, until the farmer changes it.
  static const defaultKg = 10;

  /// Where the price starts at the first tap. It is never filled in by
  /// itself, so that nobody sells at a price they did not choose.
  static const _startPrice = 50;

  final ListingDraft draft;

  /// Finds each part, to scroll to the first problem.
  final Map<FarmerField, GlobalKey> fields;
  final bool showProblems;
  final bool photoBusy;
  final Object? photoError;
  final ValueChanged<PhotoSource> onPhoto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final now = ref.watch(clockProvider)();
    final form = ref.read(listingDraftProvider.notifier);
    final problems = showProblems ? draft.problems(now) : <DraftProblem>{};

    String numbered(int number, String label) =>
        '${formatNumber(number, nepali: l10n.isNepali)}. $label';
    Widget title(int number, String label) => Semantics(
      header: true,
      child: Text(numbered(number, label), style: text.labelMedium),
    );
    Widget section(FarmerField field, List<Widget> children) => Column(
      key: fields[field],
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.sm,
      children: [
        ...children,
        for (final problem in problems.intersection(field.problems))
          ProblemText(l10n.draftProblem(problem)),
      ],
    );

    return SingleChildScrollView(
      padding: const EdgeInsets.all(Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.xl,
        children: [
          section(FarmerField.photo, [
            title(1, l10n.photoLabel),
            FarmerPhotoField(
              photo: draft.photo,
              busy: photoBusy,
              onPick: onPhoto,
            ),
            if (photoError != null) ProblemText(l10n.errorFrom(photoError!)),
          ]),
          section(FarmerField.produce, [
            title(2, l10n.chooseProduce),
            _produce(context, ref, form),
          ]),
          section(FarmerField.quantity, [
            FarmerAmountField(
              label: numbered(3, l10n.quantityLabel),
              unit: l10n.unitKg,
              value: draft.quantityKg ?? defaultKg.toDouble(),
              start: defaultKg,
              decreaseLabel: l10n.buyLess,
              increaseLabel: l10n.buyMore,
              typeLabel: l10n.buyTypeKg,
              missing: l10n.draftQuantityInvalid,
              onChanged: (value) =>
                  form.edit((d) => d.copyWith(quantityKg: value)).ignore(),
            ),
            Text(
              l10n.typeNumberHint,
              style: text.bodySmall!.copyWith(color: KisanColors.inkSoft),
            ),
          ]),
          section(FarmerField.price, [
            FarmerAmountField(
              label: numbered(4, l10n.priceLabel),
              unit: l10n.isNepali ? 'रु' : 'Rs',
              value: draft.pricePerKg,
              start: _startPrice,
              isPrice: true,
              decreaseLabel: l10n.priceLess,
              increaseLabel: l10n.priceMore,
              typeLabel: l10n.priceType,
              missing: l10n.draftPriceInvalid,
              onChanged: (value) =>
                  form.edit((d) => d.copyWith(pricePerKg: value)).ignore(),
            ),
          ]),
          section(FarmerField.placeAndDate, [
            title(5, l10n.placeAndDate),
            FarmerPlaceDateRow(draft: draft, now: now),
            FarmerPickupPoint(
              // A new listing looks for its own point.
              key: ValueKey(draft.id),
              marked: draft.location != null,
              locatesItself: draft.locatesItself,
            ),
          ]),
        ],
      ),
    );
  }

  Widget _produce(
    BuildContext context,
    WidgetRef ref,
    ListingDraftController form,
  ) {
    final l10n = context.l10n;
    final types = ref.watch(produceTypesProvider);
    if (types.value case final items?) {
      return FarmerProduceGrid(
        types: items,
        selectedId: draft.produceTypeId,
        onSelect: (id) =>
            form.edit((d) => d.copyWith(produceTypeId: id)).ignore(),
      );
    }
    if (types.isLoading) return const FarmerProduceGridSkeleton();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.md,
      children: [
        ProblemText(l10n.errorFrom(types.error!)),
        KisanButton(
          label: l10n.actionRetry,
          kind: KisanButtonKind.secondary,
          onPressed: () => ref.invalidate(produceTypesProvider),
        ),
      ],
    );
  }
}
