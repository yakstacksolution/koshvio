import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/koshvio_dialog.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/subscription.dart';
import '../../../domain/entities/subscription_plan.dart';
import '../../cubit/subscription_cubit.dart';
import '../../widgets/admin_widgets.dart';

class SubscriptionPage extends StatelessWidget {
  const SubscriptionPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<SubscriptionCubit>()..load(),
      child: const _SubscriptionView(),
    );
  }
}

class _SubscriptionView extends StatelessWidget {
  const _SubscriptionView();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: const CustomAppBar(
          title: 'Subscriptions',
          bottom: TabBar(
            tabs: [
              Tab(text: 'Plans'),
              Tab(text: 'Tracking'),
            ],
          ),
        ),
        body: BlocBuilder<SubscriptionCubit, SubscriptionState>(
          builder: (context, state) {
            final cubit = context.read<SubscriptionCubit>();
            if (state.loading && state.plans.isEmpty) {
              return const AdminLoading();
            }
            if (state.error != null && state.plans.isEmpty) {
              return AdminErrorState(
                message: state.error!,
                onRetry: cubit.load,
              );
            }
            return TabBarView(
              children: [
                _PlansTab(plans: state.plans),
                _TrackingTab(state: state),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PlansTab extends StatelessWidget {
  const _PlansTab({required this.plans});
  final List<SubscriptionPlan> plans;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: plans.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, i) => _PlanTile(plan: plans[i]),
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({required this.plan});
  final SubscriptionPlan plan;

  Future<void> _edit(BuildContext context) async {
    final priceController = TextEditingController(
      text: plan.price.toStringAsFixed(0),
    );
    bool active = plan.active;
    final cubit = context.read<SubscriptionCubit>();

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setState) => KoshvioDialog(
          title: 'Edit ${plan.label}',
          icon: Icons.workspace_premium_outlined,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () async {
                final price =
                    double.tryParse(priceController.text.trim()) ?? plan.price;
                try {
                  await cubit.savePlan(
                    plan.copyWith(price: price, active: active),
                  );
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                    AppUtils.showSnackBar(
                      dialogContext,
                      MsgType.success,
                      'Plan updated',
                    );
                  }
                } catch (e) {
                  if (dialogContext.mounted) {
                    AppUtils.showSnackBar(dialogContext, MsgType.error, '$e');
                  }
                }
              },
              child: const Text('Save'),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Price (Rs.)',
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Active'),
                value: active,
                onChanged: (v) => setState(() => active = v),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: () => _edit(context),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${plan.durationMonths}',
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w700,
                fontSize: 18,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  plan.label,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: adminPrimaryText(context),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${plan.durationMonths} month(s)',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: adminMutedText(context),
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                formatCurrency(plan.price),
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: adminPrimaryText(context),
                ),
              ),
              const SizedBox(height: 4),
              StatusBadge(
                label: plan.active ? 'Active' : 'Disabled',
                color: plan.active ? AppColors.success : AppColors.muted,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackingTab extends StatelessWidget {
  const _TrackingTab({required this.state});
  final SubscriptionState state;

  @override
  Widget build(BuildContext context) {
    Widget bucket(String title, SubscriptionStatus status, Color color) {
      final shops = state.shopsByStatus(status);
      return AdminSection(
        title: '$title (${shops.length})',
        child: shops.isEmpty
            ? Text(
                'No shops',
                style: TextStyle(color: adminMutedText(context), fontSize: 13),
              )
            : Column(
                children: shops.take(20).map((shop) {
                  final expires = shop.subscription.expiresAt;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            shop.name,
                            style: TextStyle(
                              fontSize: 13.5,
                              color: adminPrimaryText(context),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          expires != null ? formatShortDate(expires) : '—',
                          style: TextStyle(
                            fontSize: 12,
                            color: adminMutedText(context),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        bucket('Active', SubscriptionStatus.active, AppColors.success),
        const SizedBox(height: 12),
        bucket('Expired', SubscriptionStatus.expired, AppColors.danger),
        const SizedBox(height: 12),
        bucket('Pending', SubscriptionStatus.pending, AppColors.warning),
        const SizedBox(height: 12),
        bucket('No plan', SubscriptionStatus.none, AppColors.muted),
      ],
    );
  }
}
