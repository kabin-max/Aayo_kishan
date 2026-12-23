import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/format/nepal_time.dart';
import '../../../core/limits.dart';
import '../../../core/providers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../l10n/l10n.dart';
import '../state/listing_draft.dart';
import '../state/listing_draft_controller.dart';
import 'farmer_parts.dart';

/// Place and last day in one row. Both are filled in already, so most farmers
/// never open the sheet behind it.
class FarmerPlaceDateRow extends StatelessWidget {
  const FarmerPlaceDateRow({super.key, required this.draft, required this.now});

  final ListingDraft draft;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final place = [
      draft.municipality.trim(),
      draft.district.trim(),
    ].where((part) => part.isNotEmpty).join(', ');
    final change = Text(
      l10n.actionChange,
      style: text.labelMedium!.copyWith(color: KisanColors.sindoor),
    );
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 12;
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: KisanCard(
          tinted: true,
          radius: Corner.control,
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (context) => const _PlaceDateSheet(),
          ),
          child: Row(
            spacing: Gap.md,
            children: [
              const Icon(
                Icons.location_on_outlined,
                size: 24,
                color: KisanColors.sindoor,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (place.isNotEmpty) Text(place, style: text.bodyLarge),
                    Text(
                      untilDay(context, draft.availableUntil, now),
                      style: text.bodyMedium,
                    ),
                    if (isLarge) change,
                  ],
                ),
              ),
              if (!isLarge) change,
            ],
          ),
        ),
      ),
    );
  }
}

/// Every change is kept at once, like the rest of the form.
class _PlaceDateSheet extends ConsumerStatefulWidget {
  const _PlaceDateSheet();

  @override
  ConsumerState<_PlaceDateSheet> createState() => _PlaceDateSheetState();
}

class _PlaceDateSheetState extends ConsumerState<_PlaceDateSheet> {
  late final _municipality = TextEditingController(text: _draft.municipality);
  late final _district = TextEditingController(text: _draft.district);

  ListingDraft get _draft => ref.read(listingDraftProvider).requireValue;
  ListingDraftController get _form => ref.read(listingDraftProvider.notifier);

  @override
  void dispose() {
    _municipality.dispose();
    _district.dispose();
    super.dispose();
  }

  Future<void> _pickDate(DateTime today, DateTime last) async {
    final chosen = _draft.availableUntil;
    final day = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: last,
      initialDate: chosen.isBefore(today) || chosen.isAfter(last)
          ? today
          : chosen,
    );
    if (day != null && mounted) _setDate(day);
  }

  void _setDate(DateTime day) =>
      _form.edit((draft) => draft.copyWith(availableUntil: day)).ignore();

  String? _placeProblem(String text) => text.trim().isEmpty
      ? context.l10n.fieldRequired
      : Limits.isName(text)
      ? null
      : context.l10n.nameTooLong;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    final draft = ref.watch(listingDraftProvider).requireValue;
    final now = ref.watch(clockProvider)();
    final today = nepalToday(now);
    final quick = [
      for (final days in const [0, 1, 3, 7])
        DateTime(today.year, today.month, today.day + days),
    ];
    final chosen = draft.availableUntil;
    final dateProblems = draft.problems(now).intersection(const {
      DraftProblem.date,
      DraftProblem.dateTooFar,
    });
    final placesFit =
        _placeProblem(_municipality.text) == null &&
        _placeProblem(_district.text) == null;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Gap.lg,
          Gap.xl,
          Gap.lg,
          Gap.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.lg,
          children: [
            Semantics(
              header: true,
              child: Text(l10n.placeAndDate, style: text.headlineSmall),
            ),
            Text(l10n.availableUntilLabel, style: text.labelMedium),
            Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              children: [
                for (final day in {...quick, chosen})
                  _DayChoice(
                    label: untilDay(context, day, now),
                    selected: day == chosen,
                    onTap: () => _setDate(day),
                  ),
                KisanButton(
                  label: l10n.dateOther,
                  icon: Icons.calendar_month_outlined,
                  kind: KisanButtonKind.secondary,
                  onPressed: () => _pickDate(today, ListingDraft.lastDay(now)),
                ),
              ],
            ),
            for (final problem in dateProblems)
              ProblemText(l10n.draftProblem(problem)),
            _place(
              l10n.municipalityLabel,
              _municipality,
              (draft, value) => draft.copyWith(municipality: value),
            ),
            _place(
              l10n.districtLabel,
              _district,
              (draft, value) => draft.copyWith(district: value),
            ),
            KisanButton(
              label: l10n.actionSave,
              onPressed: placesFit && dateProblems.isEmpty
                  ? () => Navigator.pop(context)
                  : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _place(
    String label,
    TextEditingController controller,
    ListingDraft Function(ListingDraft draft, String value) change,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Gap.sm,
    children: [
      ExcludeSemantics(
        child: Text(label, style: Theme.of(context).textTheme.labelMedium),
      ),
      Semantics(
        label: label,
        child: TextField(
          controller: controller,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            errorText: _placeProblem(controller.text),
          ),
          onChanged: (value) {
            _form.edit((draft) => change(draft, value)).ignore();
            setState(() {});
          },
        ),
      ),
    ],
  );
}

class _DayChoice extends StatelessWidget {
  const _DayChoice({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: KisanCard(
        radius: Corner.control,
        selected: selected,
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 14),
        onTap: onTap,
        child: Text(label, style: Theme.of(context).textTheme.labelLarge),
      ),
    ),
  );
}
