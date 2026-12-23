import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/offline_banner.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/kisan_theme.dart';
import '../../../core/widgets/kisan_button.dart';
import '../../../core/widgets/kisan_header.dart';
import '../../../core/widgets/state_message.dart';
import '../../../core/widgets/status_pill.dart';
import '../../../l10n/l10n.dart';
import '../../auth/state/session_controller.dart';
import '../../listings/widgets/report_sheet.dart';
import '../../profile/data/profile.dart';
import '../data/order.dart';
import '../state/orders_controller.dart';
import '../widgets/order_detail_actions.dart';
import '../widgets/order_detail_contact.dart';
import '../widgets/order_detail_loading.dart';
import '../widgets/order_detail_produce.dart';
import '../widgets/order_detail_rating.dart';
import '../widgets/order_detail_status.dart';

/// One order, for the farmer and the buyer.
class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.id});

  final String id;

  /// Opened from a notification there is nothing to go back to.
  void _back(BuildContext context, UserRole? role) {
    if (context.canPop()) return context.pop();
    context.go(role == UserRole.farmer ? Routes.requests : Routes.orders);
  }

  Future<void> _refresh(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    try {
      ref.invalidate(serverOrderProvider(id));
      await ref.read(serverOrderProvider(id).future);
    } on Exception catch (error) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(l10n.errorFrom(error))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final role = ref.watch(roleProvider);
    final loaded = ref.watch(orderProvider(id));
    final order = loaded.value;
    final status = order?.statusAt(ref.watch(clockProvider)());
    final isLarge = MediaQuery.textScalerOf(context).scale(10) > 12;
    return Scaffold(
      body: Column(
        children: [
          KisanHeader(
            title: l10n.orderTitle,
            onBack: () => _back(context, role),
            backLabel: l10n.actionBack,
            trailing: status == null || isLarge
                ? null
                : StatusPill(
                    label: l10n.orderStatus(status),
                    tone: orderTone(status),
                  ),
          ),
          const OfflineBanner(),
          Expanded(
            child: switch (loaded) {
              _ when order != null && role != null => RefreshIndicator(
                onRefresh: () => _refresh(context, ref),
                child: _content(context, order, status!, role, isLarge),
              ),
              AsyncError(:final error, isLoading: false) => _failed(
                context,
                ref,
                error,
                role,
              ),
              _ => const OrderDetailLoading(),
            },
          ),
        ],
      ),
    );
  }

  Widget _failed(
    BuildContext context,
    WidgetRef ref,
    Object error,
    UserRole? role,
  ) {
    final l10n = context.l10n;
    // Trying again only helps when the order exists and is theirs.
    final isGone =
        error is ApiException &&
        (error.code == ErrorCode.notFound || error.code == ErrorCode.forbidden);
    return StateMessage(
      icon: error is ApiException && error.isConnection
          ? Icons.wifi_off_rounded
          : Icons.error_outline_rounded,
      title: l10n.loadFailed,
      body: l10n.errorFrom(error),
      actionLabel: isGone ? l10n.actionBack : l10n.actionRetry,
      onAction: () => isGone
          ? _back(context, role)
          : ref.invalidate(serverOrderProvider(id)),
    );
  }

  Widget _content(
    BuildContext context,
    Order order,
    OrderStatus status,
    UserRole role,
    bool isLarge,
  ) {
    final l10n = context.l10n;
    final isBuyer = role != UserRole.farmer;
    final until = formatOrderTime(order.expiresAt, l10n);
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(Gap.lg, Gap.lg, Gap.lg, Gap.xl),
      child: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Gap.lg,
          children: [
            OrderDetailStatus(
              status: status,
              showPill: isLarge,
              note: status != OrderStatus.requested
                  ? null
                  : isBuyer
                  ? l10n.farmerAnswersBefore(until)
                  : l10n.answerBefore(until),
            ),
            OrderDetailProduce(order: order),
            OrderDetailContact(order: order, status: status, isBuyer: isBuyer),
            if (isBuyer && status == OrderStatus.completed)
              OrderDetailRating(order: order),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                OrderDetailActions(order: order, role: role),
                KisanButton(
                  kind: KisanButtonKind.secondary,
                  icon: Icons.flag_outlined,
                  label: l10n.report,
                  onPressed: () => showReportSheet(
                    context,
                    target: ReportTarget.user,
                    targetId: order.counterpart.id,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
