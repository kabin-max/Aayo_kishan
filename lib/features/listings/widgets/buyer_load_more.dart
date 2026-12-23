import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/state/paged_controller.dart';
import '../../../core/theme/kisan_colors.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../l10n/l10n.dart';

/// The end of a list that is built as it scrolls. Coming near it loads the
/// next page. After an error the user decides when to try again.
class BuyerLoadMore extends StatefulWidget {
  BuyerLoadMore({super.key, required Paged<Object?> page, required this.onLoad})
    : canLoad = page.hasMore && !page.isLoadingMore,
      isLoading = page.isLoadingMore,
      error = page.loadMoreError;

  final bool canLoad;
  final bool isLoading;
  final ErrorCode? error;
  final VoidCallback onLoad;

  @override
  State<BuyerLoadMore> createState() => _BuyerLoadMoreState();
}

class _BuyerLoadMoreState extends State<BuyerLoadMore> {
  @override
  void initState() {
    super.initState();
    _loadIfNeeded();
  }

  @override
  void didUpdateWidget(BuyerLoadMore old) {
    super.didUpdateWidget(old);
    _loadIfNeeded();
  }

  void _loadIfNeeded() {
    if (!widget.canLoad || widget.error != null) return;
    // The list may not change while it is being built.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.canLoad && widget.error == null) widget.onLoad();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (widget.error case final error?) {
      return Column(
        spacing: Gap.md,
        children: [
          Text(l10n.error(error), textAlign: TextAlign.center),
          KisanButton(
            label: l10n.actionRetry,
            kind: KisanButtonKind.secondary,
            onPressed: widget.onLoad,
          ),
        ],
      );
    }
    if (!widget.isLoading && !widget.canLoad) return const SizedBox.shrink();
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: CircularProgressIndicator(
          color: KisanColors.sindoor,
          semanticsLabel: l10n.loading,
        ),
      ),
    );
  }
}
