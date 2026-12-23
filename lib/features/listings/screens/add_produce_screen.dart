import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/l10n.dart';
import '../state/listing_draft.dart';
import '../state/listing_draft_controller.dart';
import '../widgets/farmer_form.dart';
import '../widgets/farmer_parts.dart';

class AddProduceScreen extends ConsumerStatefulWidget {
  const AddProduceScreen({super.key});

  @override
  ConsumerState<AddProduceScreen> createState() => _AddProduceScreenState();
}

class _AddProduceScreenState extends ConsumerState<AddProduceScreen> {
  final _fields = {for (final field in FarmerField.values) field: GlobalKey()};
  bool _photoBusy = false;
  bool _posting = false;

  /// Set by the first try to post. From then on every field says what is
  /// wrong until it is right.
  bool _showProblems = false;
  Object? _photoError;

  ListingDraftController get _form => ref.read(listingDraftProvider.notifier);

  @override
  void initState() {
    super.initState();
    // Android may have closed the app while the camera was open.
    unawaited(Future.microtask(_recoverPhoto));
  }

  Future<void> _recoverPhoto() async {
    if (!mounted) return;
    try {
      await _form.recoverPhoto();
    } on Exception catch (error) {
      if (mounted) setState(() => _photoError = error);
    }
  }

  Future<void> _photo(
    Future<void> Function(ListingDraftController form) load,
  ) async {
    if (!mounted || _photoBusy) return;
    setState(() {
      _photoBusy = true;
      _photoError = null;
    });
    try {
      await load(_form);
    } on Exception catch (error) {
      _photoError = error;
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  void _leave() =>
      context.canPop() ? context.pop() : context.go(Routes.produce);

  Future<void> _post() async {
    if (_posting) return;
    setState(() => _posting = true);
    final offline = !(ref.read(isOnlineProvider).value ?? true);
    try {
      // The form shows this amount until the farmer changes it.
      await _form.edit(
        (draft) => draft.copyWith(
          quantityKg: draft.quantityKg ?? FarmerForm.defaultKg.toDouble(),
        ),
      );
      final problems = await _form.submit();
      if (!mounted) return;
      if (problems.isEmpty) {
        if (offline) showNote(context, context.l10n.queueSavedOffline);
        return _leave();
      }
      setState(() => _showProblems = true);
      _scrollTo(problems);
    } on Exception catch (error) {
      if (mounted) showNote(context, context.l10n.errorFrom(error));
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  void _scrollTo(Set<DraftProblem> problems) {
    final first = FarmerField.values.firstWhere(
      (field) => field.problems.any(problems.contains),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _fields[first]!.currentContext;
      if (target == null) return;
      unawaited(
        Scrollable.ensureVisible(
          target,
          duration: Motion.normal,
          curve: Motion.curve,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final draft = ref.watch(listingDraftProvider);
    final value = draft.value;
    final offline = !(ref.watch(isOnlineProvider).value ?? true);
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KisanHeader(
            title: l10n.addProduce,
            onBack: _leave,
            backLabel: l10n.actionBack,
          ),
          if (offline) OfflineBanner(message: l10n.queueOfflineForm),
          Expanded(
            child: value != null
                ? FarmerForm(
                    draft: value,
                    fields: _fields,
                    showProblems: _showProblems,
                    photoBusy: _photoBusy,
                    photoError: _photoError,
                    onPhoto: (source) =>
                        _photo((form) => form.addPhoto(source)),
                  )
                : draft.hasError
                ? StateMessage(
                    icon: Icons.error_outline_rounded,
                    title: l10n.loadFailed,
                    body: l10n.errorFrom(draft.error!),
                    actionLabel: l10n.actionRetry,
                    onAction: () => ref.invalidate(listingDraftProvider),
                  )
                : const Padding(
                    padding: EdgeInsets.all(Gap.lg),
                    child: SingleChildScrollView(
                      child: CardSkeletons(height: 176),
                    ),
                  ),
          ),
          if (value != null)
            DecoratedBox(
              decoration: const BoxDecoration(
                color: KisanColors.limestone,
                border: Border(top: kisanBorder),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(Gap.lg),
                  child: SizedBox(
                    width: double.infinity,
                    child: KisanButton(
                      label: l10n.postListing,
                      busy: _posting,
                      onPressed: _photoBusy ? null : _post,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
