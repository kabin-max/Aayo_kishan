import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/format/bikram_sambat.dart';
import '../../../core/format/nepal_time.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../l10n/l10n.dart';

/// "Until today", "Until tomorrow" or "Until 26 Dec" (BS in Nepali).
String untilDay(BuildContext context, DateTime day, DateTime now) {
  final l10n = context.l10n;
  final today = nepalToday(now);
  if (day == today) return l10n.availableUntilDate(l10n.dateToday);
  if (day == DateTime(today.year, today.month, today.day + 1)) {
    return l10n.availableUntilDate(l10n.dateTomorrow);
  }
  return l10n.availableUntilDate(
    formatNepalDay(day, nepali: l10n.isNepali, localeName: l10n.localeName),
  );
}

void showNote(BuildContext context, String text) =>
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

/// Loads a list again. What is shown stays, and a failure is said in words.
Future<void> refreshOrTell(
  BuildContext context,
  Future<void> Function() refresh,
) async {
  try {
    await refresh();
  } on ApiException catch (error) {
    if (context.mounted) showNote(context, context.l10n.error(error.code));
  }
}

/// A problem in words, right beside what caused it.
class ProblemText extends StatelessWidget {
  const ProblemText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Gap.sm,
      children: [
        const Icon(
          Icons.error_outline_rounded,
          size: 20,
          color: KisanColors.error,
        ),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.labelMedium!
                .copyWith(color: KisanColors.error),
          ),
        ),
      ],
    ),
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: Gap.sm),
    child: Semantics(
      header: true,
      child: Text(text, style: Theme.of(context).textTheme.titleLarge),
    ),
  );
}

/// Boxes in the shape of the cards to come.
class CardSkeletons extends StatelessWidget {
  const CardSkeletons({super.key, required this.height});

  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.l10n.loading,
    liveRegion: true,
    child: Column(
      spacing: Gap.lg,
      children: [
        Skeleton(height: height, radius: 16),
        Skeleton(height: height, radius: 16),
      ],
    ),
  );
}

/// The end of a list. Loads the next page as soon as it is nearly in view, and
/// lets the user try again when that fails.
class NextPage<T> extends StatefulWidget {
  /// Give it the page's cursor as key, so every page loads by itself.
  const NextPage({super.key, required this.page, required this.onLoad});

  final Paged<T> page;
  final VoidCallback onLoad;

  @override
  State<NextPage<T>> createState() => _NextPageState<T>();
}

class _NextPageState<T> extends State<NextPage<T>> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.page.loadMoreError == null) widget.onLoad();
    });
  }

  @override
  Widget build(BuildContext context) {
    final error = widget.page.loadMoreError;
    if (error == null) return const Skeleton(height: 96, radius: 16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Gap.md,
      children: [
        ProblemText(context.l10n.error(error)),
        KisanButton(
          label: context.l10n.actionRetry,
          kind: KisanButtonKind.secondary,
          onPressed: widget.onLoad,
        ),
      ],
    );
  }
}
