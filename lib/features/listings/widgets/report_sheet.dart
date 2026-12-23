import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/limits.dart';
import '../../../core/providers.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_card.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../l10n/l10n.dart';
import '../../auth/widgets/inline_error.dart';
import '../data/reports_repository.dart';

export '../data/reports_repository.dart' show ReportTarget;

/// Asks what is wrong and reports a listing or a person to the Kisan team.
/// Says so when it was sent.
Future<void> showReportSheet(
  BuildContext context, {
  required ReportTarget target,
  required String targetId,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final sentText = context.l10n.reportSent;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    builder: (_) => _ReportSheet(target: target, targetId: targetId),
  );
  if (sent ?? false) {
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(sentText)));
  }
}

/// The names are sent to the server, for the Kisan team.
enum _Reason { fake, abuse, noShow, other }

class _ReportSheet extends ConsumerStatefulWidget {
  const _ReportSheet({required this.target, required this.targetId});

  final ReportTarget target;
  final String targetId;

  @override
  ConsumerState<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<_ReportSheet> {
  final _comment = TextEditingController();
  _Reason? _reason;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final comment = _comment.text.trim();
    final text = [_reason!.name, if (comment.isNotEmpty) comment].join(': ');
    if (!Limits.isText(text)) {
      setState(() => _error = context.l10n.textTooLong);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(reportsRepositoryProvider)
          .send(widget.target, widget.targetId, text);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = context.l10n.errorFrom(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_busy,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          Gap.lg,
          Gap.lg,
          Gap.lg,
          Gap.lg + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.md,
          children: [
            Row(
              spacing: Gap.md,
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      l10n.reportReasonLabel,
                      style: text.headlineSmall,
                    ),
                  ),
                ),
                KisanIconButton(
                  icon: Icons.close_rounded,
                  label: l10n.actionClose,
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                ),
              ],
            ),
            for (final reason in _Reason.values)
              // Nobody meets a listing.
              if (reason != _Reason.noShow ||
                  widget.target == ReportTarget.user)
                _reasonCard(reason),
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
              label: l10n.reportSend,
              busy: _busy,
              onPressed: _reason == null ? null : _send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _reasonCard(_Reason reason) {
    final l10n = context.l10n;
    final selected = reason == _reason;
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        checked: selected,
        child: KisanCard(
          selected: selected,
          radius: Corner.control,
          padding: const EdgeInsets.symmetric(
            horizontal: Gap.lg,
            vertical: Gap.md,
          ),
          onTap: _busy ? null : () => setState(() => _reason = reason),
          child: Row(
            spacing: Gap.md,
            children: [
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                size: 24,
                color: selected ? KisanColors.sindoor : KisanColors.inkSoft,
              ),
              Expanded(
                child: Text(
                  switch (reason) {
                    _Reason.fake => l10n.reportFake,
                    _Reason.abuse => l10n.reportAbuse,
                    _Reason.noShow => l10n.reportNoShow,
                    _Reason.other => l10n.reportOther,
                  },
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
