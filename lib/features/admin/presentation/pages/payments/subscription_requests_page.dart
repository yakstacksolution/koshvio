import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/widgets/koshvio_dialog.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/subscription_payment.dart';
import '../../cubit/payment_cubit.dart';
import '../../widgets/admin_widgets.dart';

/// Super-admin review of subscription payment requests — both new-shop
/// registrations and renewals of expired shops. Renewals previously had no
/// admin surface because the shop stays "approved" while only its subscription
/// expires; this lists every pending `subscription_payments` doc.
class SubscriptionRequestsPage extends StatelessWidget {
  const SubscriptionRequestsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<PaymentCubit>()..load(),
      child: const _RequestsView(),
    );
  }
}

class _RequestsView extends StatelessWidget {
  const _RequestsView();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: adminScaffold(context),
        appBar: const CustomAppBar(
          title: 'Subscription requests',
          bottom: TabBar(
            tabs: [
              Tab(text: 'Pending'),
              Tab(text: 'History'),
            ],
          ),
        ),
        body: BlocBuilder<PaymentCubit, PaymentState>(
          builder: (context, state) {
            final cubit = context.read<PaymentCubit>();
            if (state.loading && state.payments.isEmpty) {
              return const AdminLoading();
            }
            if (state.error != null && state.payments.isEmpty) {
              return AdminErrorState(message: state.error!, onRetry: cubit.load);
            }
            // Shows every subscription payment request — first-time shop
            // activations (registration) and renewals of expired shops.
            // Approving fully activates the shop + subscription via
            // reviewPayment; rejecting blocks a registration or restores a
            // renewal's prior state.
            return TabBarView(
              children: [
                _RequestList(
                  payments: state.pending,
                  onRefresh: cubit.load,
                  reviewable: true,
                  emptyText: 'No pending requests',
                ),
                _RequestList(
                  payments: state.history,
                  onRefresh: cubit.load,
                  reviewable: false,
                  emptyText: 'No reviewed requests yet',
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RequestList extends StatelessWidget {
  const _RequestList({
    required this.payments,
    required this.onRefresh,
    required this.reviewable,
    required this.emptyText,
  });

  final List<SubscriptionPayment> payments;
  final Future<void> Function() onRefresh;
  final bool reviewable;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (payments.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * 0.3),
            AdminEmptyState(
              icon: Icons.receipt_long_rounded,
              title: emptyText,
            ),
          ],
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        itemCount: payments.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) =>
            _RequestTile(payment: payments[i], reviewable: reviewable),
      ),
    );
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.payment, required this.reviewable});

  final SubscriptionPayment payment;
  final bool reviewable;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: () => _openReview(context, payment, reviewable),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              payment.type == 'subscription_renewal'
                  ? Icons.autorenew_rounded
                  : Icons.storefront_rounded,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  payment.businessName ?? 'Business',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: adminPrimaryText(context),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${_typeLabel(payment.type)} · '
                  '${payment.planLabel ?? 'Plan'} · '
                  '${formatShortDate(payment.submittedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    color: adminMutedText(context),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCurrency(payment.amount),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: adminPrimaryText(context),
                ),
              ),
              const SizedBox(height: 4),
              StatusBadge(
                label: payment.status.label,
                color: _statusColor(payment.status),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _typeLabel(String type) => switch (type) {
  'subscription_renewal' => 'Renewal',
  'shop_registration' => 'Registration',
  _ => 'Subscription',
};

Color _statusColor(PaymentStatus status) => switch (status) {
  PaymentStatus.pending => AppColors.warning,
  PaymentStatus.approved => AppColors.success,
  PaymentStatus.rejected => AppColors.danger,
};

Future<void> _openReview(
  BuildContext context,
  SubscriptionPayment payment,
  bool reviewable,
) {
  final cubit = context.read<PaymentCubit>();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: adminCardColor(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _ReviewSheet(payment: payment, reviewable: reviewable),
    ),
  );
}

class _ReviewSheet extends StatefulWidget {
  const _ReviewSheet({required this.payment, required this.reviewable});

  final SubscriptionPayment payment;
  final bool reviewable;

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  bool _busy = false;

  Future<void> _review(bool approve) async {
    if (_busy) return;
    String? remarks;
    if (!approve) {
      remarks = await _askRemarks(context);
      if (remarks == null) return; // cancelled
      if (!mounted) return;
    }
    setState(() => _busy = true);
    try {
      await context.read<PaymentCubit>().review(
        payment: widget.payment,
        approve: approve,
        remarks: remarks,
      );
      if (mounted) {
        Navigator.of(context).pop();
        AppUtils.showSnackBar(
          context,
          MsgType.success,
          approve ? 'Request approved' : 'Request rejected',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        AppUtils.showSnackBar(context, MsgType.error, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.payment;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: 12 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: adminBorderColor(context),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Text(
              p.businessName ?? 'Business',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: adminPrimaryText(context),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${_typeLabel(p.type)} · ${p.planLabel ?? 'Plan'} · '
              '${formatCurrency(p.amount)}',
              style: TextStyle(color: adminMutedText(context), fontSize: 13),
            ),
            const SizedBox(height: 14),
            if (p.proofUrl != null && p.proofUrl!.isNotEmpty)
              Container(
                height: 260,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: adminScaffold(context),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: adminBorderColor(context)),
                ),
                clipBehavior: Clip.antiAlias,
                child: InteractiveViewer(
                  minScale: 0.8,
                  maxScale: 3,
                  child: Image.network(
                    p.proofUrl!,
                    fit: BoxFit.contain,
                    loadingBuilder: (context, child, progress) =>
                        progress == null ? child : const AdminLoading(),
                    errorBuilder: (_, _, _) => const Center(
                      child: Text('Payment proof could not be displayed.'),
                    ),
                  ),
                ),
              )
            else
              Text(
                'No payment proof attached.',
                style: TextStyle(color: adminMutedText(context)),
              ),
            if (p.remarks != null && p.remarks!.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                'Remarks: ${p.remarks}',
                style: TextStyle(color: adminMutedText(context), fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 18),
            if (widget.reviewable)
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : () => _review(false),
                      icon: const Icon(Icons.close_rounded, size: 18),
                      label: const Text('Reject'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(color: AppColors.danger),
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _busy ? null : () => _review(true),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Approve'),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.success,
                        minimumSize: const Size.fromHeight(48),
                      ),
                    ),
                  ),
                ],
              )
            else
              StatusBadge(
                label: p.status.label,
                color: _statusColor(p.status),
              ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _askRemarks(BuildContext context) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => KoshvioDialog(
      title: 'Reject request',
      icon: Icons.report_gmailerrorred_outlined,
      accentColor: AppColors.danger,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () =>
              Navigator.of(dialogContext).pop(controller.text.trim()),
          child: const Text('Reject'),
        ),
      ],
      child: TextField(
        controller: controller,
        maxLines: 2,
        decoration: const InputDecoration(
          labelText: 'Reason (optional)',
          isDense: true,
        ),
      ),
    ),
  );
}
