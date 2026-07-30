import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../../core/widgets/koshvio_dialog.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/admin_shop.dart';
import '../../../domain/entities/subscription.dart';
import '../../../domain/entities/subscription_payment.dart';
import '../../cubit/payment_cubit.dart';
import '../../cubit/shop_mgmt_cubit.dart';
import '../../widgets/admin_widgets.dart';
import 'shop_list_page.dart';

class ShopDetailPage extends StatelessWidget {
  const ShopDetailPage({super.key, required this.shop, required this.cubit});

  final AdminShop shop;
  final ShopMgmtCubit cubit;

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider.value(value: cubit),
        BlocProvider(create: (_) => sl<PaymentCubit>()..load()),
      ],
      child: _ShopDetailView(shopId: shop.id),
    );
  }
}

class _ShopDetailView extends StatelessWidget {
  const _ShopDetailView({required this.shopId});
  final String shopId;

  Future<void> _approveRenewal(
    BuildContext context,
    AdminShop shop,
    SubscriptionPayment payment,
  ) async {
    final paymentCubit = context.read<PaymentCubit>();
    final shopCubit = context.read<ShopMgmtCubit>();
    await showConfirmActionDialog(
      context,
      title: 'Approve renewal',
      message:
          'Approve ${payment.planLabel ?? 'this plan'} for "${shop.name}" '
          'and extend its subscription?',
      confirmLabel: 'Approve',
      confirmColor: AppColors.success,
      action: () async {
        await paymentCubit.review(payment: payment, approve: true);
        await shopCubit.load();
      },
    );
  }

  Future<void> _changeStatus(
    BuildContext context,
    AdminShop shop,
    ShopAccessStatus target,
  ) async {
    final cubit = context.read<ShopMgmtCubit>();
    final reasonController = TextEditingController();
    final needsReason = target != ShopAccessStatus.active;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => KoshvioDialog(
        title: '${target.label} shop',
        icon: target == ShopAccessStatus.active
            ? Icons.check_circle_outline_rounded
            : Icons.admin_panel_settings_outlined,
        accentColor: shopStatusColor(target),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: shopStatusColor(target),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(target.label),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              target == ShopAccessStatus.active
                  ? 'Approve "${shop.name}" and restore full access?'
                  : 'This will ${target.label.toLowerCase()} "${shop.name}" '
                        'and disable data sync until reactivated.',
            ),
            if (needsReason) ...[
              const SizedBox(height: 14),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  labelText: 'Reason (optional)',
                  isDense: true,
                ),
                maxLines: 2,
              ),
            ],
          ],
        ),
      ),
    );

    if (confirmed != true || !context.mounted) return;

    await showConfirmActionDialog(
      context,
      title: 'Applying change',
      message: 'Set "${shop.name}" to ${target.label}?',
      confirmLabel: 'Confirm',
      confirmColor: shopStatusColor(target),
      action: () => cubit.updateStatus(
        shopId: shop.id,
        status: target,
        reason: reasonController.text.trim().isEmpty
            ? null
            : reasonController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CustomAppBar(title: 'Shop details'),
      body: SafeArea(
        top: false,
        bottom: true,
        child: BlocBuilder<ShopMgmtCubit, ShopMgmtState>(
          builder: (context, state) {
            if (state.loading && state.shops.isEmpty) {
              return const AdminLoading();
            }
            if (state.shops.isEmpty) {
              return AdminErrorState(
                message: state.error ?? 'Shop details are no longer available.',
                onRetry: () => context.read<ShopMgmtCubit>().load(),
              );
            }
            final matchingShops = state.shops.where((s) => s.id == shopId);
            final shop = matchingShops.isNotEmpty
                ? matchingShops.first
                : state.shops.first;
            final now = DateTime.now();
            final sub = shop.subscription;
            final subStatus = sub.effectiveStatus(now);
            final paymentState = context.watch<PaymentCubit>().state;
            SubscriptionPayment? pendingRenewal;
            for (final payment in paymentState.pending) {
              if (payment.type == 'subscription_renewal' &&
                  (payment.shopId == shop.id ||
                      payment.businessId == shop.businessId)) {
                pendingRenewal = payment;
                break;
              }
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                _Header(shop: shop, subscriptionStatus: subStatus),
                const SizedBox(height: 16),
                _QuickFacts(shop: shop, subscriptionStatus: subStatus),
                const SizedBox(height: 14),
                AdminSection(
                  title: 'Owner',
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.person_rounded,
                        label: 'Name',
                        value: shop.ownerName ?? '—',
                      ),
                      _InfoRow(
                        icon: Icons.email_rounded,
                        label: 'Email',
                        value: shop.ownerEmail ?? '—',
                      ),
                      _InfoRow(
                        icon: Icons.phone_rounded,
                        label: 'Phone',
                        value: shop.ownerPhone ?? '—',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AdminSection(
                  title: 'Shop info',
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.category_rounded,
                        label: 'Category',
                        value: shop.category.isEmpty ? '—' : shop.category,
                      ),
                      _InfoRow(
                        icon: Icons.store_rounded,
                        label: 'Type',
                        value: shop.shopType.isEmpty ? '—' : shop.shopType,
                      ),
                      _InfoRow(
                        icon: Icons.location_on_rounded,
                        label: 'Address',
                        value: shop.address.isEmpty ? '—' : shop.address,
                      ),
                      _InfoRow(
                        icon: Icons.calendar_today_rounded,
                        label: 'Registered',
                        value: formatShortDate(shop.createdAt),
                      ),
                    ],
                  ),
                ),
                if (shop.registrationProofUrl != null &&
                    shop.registrationProofUrl!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  AdminSection(
                    title: 'Registration payment proof',
                    child: _ProofPreview(url: shop.registrationProofUrl!),
                  ),
                ],
                const SizedBox(height: 14),
                AdminSection(
                  title: 'Subscription',
                  trailing: StatusBadge(
                    label: subscriptionLabel(subStatus),
                    color: subscriptionColor(subStatus),
                  ),
                  child: Column(
                    children: [
                      _InfoRow(
                        icon: Icons.card_membership_rounded,
                        label: 'Plan',
                        value: sub.planLabel ?? 'None',
                      ),
                      _InfoRow(
                        icon: Icons.event_available_rounded,
                        label: 'Expires',
                        value: sub.expiresAt != null
                            ? formatShortDate(sub.expiresAt!)
                            : '—',
                      ),
                      if (pendingRenewal != null) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: () =>
                                _approveRenewal(context, shop, pendingRenewal!),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.success,
                              minimumSize: const Size.fromHeight(48),
                            ),
                            icon: const Icon(
                              Icons.check_circle_outline_rounded,
                            ),
                            label: const Text('Approve renewal'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (pendingRenewal?.proofUrl != null &&
                    pendingRenewal!.proofUrl!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  AdminSection(
                    title: 'Renewal payment proof',
                    child: _ProofPreview(url: pendingRenewal.proofUrl!),
                  ),
                ],
                const SizedBox(height: 20),
                _StatusActions(
                  shop: shop,
                  onChange: (target) => _changeStatus(context, shop, target),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.shop, required this.subscriptionStatus});
  final AdminShop shop;
  final SubscriptionStatus subscriptionStatus;

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.primary.withValues(alpha: 0.14),
            backgroundImage: shop.logoUrl != null
                ? NetworkImage(shop.logoUrl!)
                : null,
            child: shop.logoUrl == null
                ? Text(
                    initialsFrom(shop.name, ''),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  shop.name,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: adminPrimaryText(context),
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    StatusBadge(
                      label: shop.status.label,
                      color: shopStatusColor(shop.status),
                    ),
                    StatusBadge(
                      label: subscriptionLabel(subscriptionStatus),
                      color: subscriptionColor(subscriptionStatus),
                    ),
                  ],
                ),
                if (shop.statusReason != null &&
                    shop.statusReason!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Reason: ${shop.statusReason}',
                    style: TextStyle(
                      fontSize: 12,
                      color: adminMutedText(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickFacts extends StatelessWidget {
  const _QuickFacts({required this.shop, required this.subscriptionStatus});

  final AdminShop shop;
  final SubscriptionStatus subscriptionStatus;

  @override
  Widget build(BuildContext context) {
    final expiresAt = shop.subscription.expiresAt;
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth >= 620
            ? (constraints.maxWidth - 20) / 3
            : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _FactTile(
              width: itemWidth,
              icon: Icons.verified_user_outlined,
              label: 'Shop status',
              value: shop.status.label,
              color: shopStatusColor(shop.status),
            ),
            _FactTile(
              width: itemWidth,
              icon: Icons.workspace_premium_outlined,
              label: 'Subscription',
              value: subscriptionLabel(subscriptionStatus),
              color: subscriptionColor(subscriptionStatus),
            ),
            _FactTile(
              width: itemWidth,
              icon: Icons.event_available_outlined,
              label: 'Expiry',
              value: expiresAt == null ? 'Not set' : formatShortDate(expiresAt),
              color: subscriptionStatus == SubscriptionStatus.expired
                  ? AppColors.danger
                  : AppColors.primary,
            ),
          ],
        );
      },
    );
  }
}

class _FactTile extends StatelessWidget {
  const _FactTile({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AdminCard(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: adminMutedText(context),
                      fontSize: 11.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminPrimaryText(context),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProofPreview extends StatelessWidget {
  const _ProofPreview({required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 260,
      width: double.infinity,
      decoration: BoxDecoration(
        color: adminScaffold(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: adminBorderColor(context)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InteractiveViewer(
        minScale: 0.8,
        maxScale: 3,
        child: Image.network(
          url,
          fit: BoxFit.contain,
          loadingBuilder: (context, child, progress) =>
              progress == null ? child : const AdminLoading(),
          errorBuilder: (_, _, _) => const Center(
            child: Text('Payment proof could not be displayed.'),
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 17, color: adminMutedText(context)),
          const SizedBox(width: 10),
          SizedBox(
            width: 84,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: adminMutedText(context)),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
                color: adminPrimaryText(context),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusActions extends StatelessWidget {
  const _StatusActions({required this.shop, required this.onChange});

  final AdminShop shop;
  final ValueChanged<ShopAccessStatus> onChange;

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      if (shop.status != ShopAccessStatus.active)
        _ActionButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.success),
          onPressed: () => onChange(ShopAccessStatus.active),
          icon: const Icon(Icons.check_circle_rounded, size: 18),
          label: const Text('Approve'),
        ),
      if (shop.status != ShopAccessStatus.suspended)
        _ActionButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
          onPressed: () => onChange(ShopAccessStatus.suspended),
          icon: const Icon(Icons.pause_circle_rounded, size: 18),
          label: const Text('Suspend'),
        ),
      if (shop.status != ShopAccessStatus.blocked)
        _ActionButton(
          style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
          onPressed: () => onChange(ShopAccessStatus.blocked),
          icon: const Icon(Icons.block_rounded, size: 18),
          label: const Text('Block'),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth >= 360
            ? (constraints.maxWidth - 10) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final action in actions)
              SizedBox(width: width, height: 46, child: action),
          ],
        );
      },
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.style,
    required this.onPressed,
    required this.icon,
    required this.label,
  });

  final ButtonStyle style;
  final VoidCallback onPressed;
  final Widget icon;
  final Widget label;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      style: style,
      onPressed: onPressed,
      icon: icon,
      label: label,
    );
  }
}
