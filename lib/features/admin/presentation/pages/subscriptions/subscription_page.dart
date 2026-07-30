import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/custom_dropdown.dart';
import '../../../../../core/widgets/custom_fab.dart';
import '../../../../../core/widgets/custom_switch.dart';
import '../../../../../core/widgets/custom_text_field.dart';
import '../../../../../core/widgets/koshvio_dialog.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/subscription.dart';
import '../../../domain/entities/subscription_plan.dart';
import '../../cubit/subscription_cubit.dart';
import '../../widgets/admin_widgets.dart';
import '../payments/subscription_requests_page.dart';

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
        appBar: CustomAppBar(
          title: 'Subscriptions',
          actions: [
            IconButton(
              tooltip: 'Payment requests',
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SubscriptionRequestsPage(),
                ),
              ),
              icon: const Icon(Icons.receipt_long_rounded),
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Plans'),
              Tab(text: 'Tracking'),
            ],
          ),
        ),
        floatingActionButton: Builder(
          builder: (context) => CustomFab(
            onPressed: () => showPlanEditor(context),
            icon: Icons.add_rounded,
            label: 'New plan',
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

  @override
  Widget build(BuildContext context) {
    return AdminCard(
      onTap: () => showPlanEditor(context, plan: plan),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${plan.durationValue}',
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
                  plan.durationLabel,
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

/// Opens the create (plan == null) or edit dialog for a subscription plan.
Future<void> showPlanEditor(BuildContext context, {SubscriptionPlan? plan}) {
  final cubit = context.read<SubscriptionCubit>();
  return showDialog<void>(
    context: context,
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _PlanEditorDialog(plan: plan),
    ),
  );
}

class _PlanEditorDialog extends StatefulWidget {
  const _PlanEditorDialog({this.plan});
  final SubscriptionPlan? plan;

  @override
  State<_PlanEditorDialog> createState() => _PlanEditorDialogState();
}

class _PlanEditorDialogState extends State<_PlanEditorDialog> {
  late final TextEditingController _label;
  late final TextEditingController _value;
  late final TextEditingController _price;
  late PlanDurationUnit _unit;
  late bool _active;
  bool _saving = false;

  bool get _isEditing => widget.plan != null;

  @override
  void initState() {
    super.initState();
    final plan = widget.plan;
    _label = TextEditingController(text: plan?.label ?? '');
    _value = TextEditingController(text: (plan?.durationValue ?? 1).toString());
    _price = TextEditingController(
      text: plan == null ? '' : plan.price.toStringAsFixed(0),
    );
    _unit = plan?.durationUnit ?? PlanDurationUnit.month;
    _active = plan?.active ?? true;
  }

  @override
  void dispose() {
    _label.dispose();
    _value.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final label = _label.text.trim();
    final value = int.tryParse(_value.text.trim()) ?? 0;
    final price = double.tryParse(_price.text.trim());
    if (label.isEmpty) {
      AppUtils.showSnackBar(context, MsgType.error, 'Enter a plan name');
      return;
    }
    if (value <= 0) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Duration must be at least 1',
      );
      return;
    }
    if (price == null || price < 0) {
      AppUtils.showSnackBar(context, MsgType.error, 'Enter a valid price');
      return;
    }

    setState(() => _saving = true);
    final cubit = context.read<SubscriptionCubit>();
    try {
      if (_isEditing) {
        await cubit.savePlan(
          widget.plan!.copyWith(
            label: label,
            price: price,
            active: _active,
            durationValue: value,
            durationUnit: _unit,
          ),
        );
      } else {
        await cubit.createPlan(
          SubscriptionPlan(
            id: '',
            label: label,
            durationValue: value,
            durationUnit: _unit,
            price: price,
            active: _active,
          ),
        );
      }
      if (mounted) {
        Navigator.of(context).pop();
        AppUtils.showSnackBar(
          context,
          MsgType.success,
          _isEditing ? 'Plan updated' : 'Plan created',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppUtils.showSnackBar(context, MsgType.error, '$e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return KoshvioDialog(
      title: _isEditing ? 'Edit plan' : 'New plan',
      icon: Icons.workspace_premium_outlined,
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomTextField(
            controller: _label,
            labelText: 'Plan name',
            hintText: 'e.g. 2 Minute Trial',
            icon: Icons.badge_outlined,
            validator: (_) => null,
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: CustomTextField(
                  controller: _value,
                  labelText: 'Duration',
                  keyboardType: TextInputType.number,
                  validator: (_) => null,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomDropdown<PlanDurationUnit>(
                  labelText: 'Unit',
                  value: _unit,
                  items: PlanDurationUnit.values,
                  itemLabelBuilder: (u) =>
                      planDurationLabel(2, u).split(' ').last,
                  onChanged: (u) =>
                      setState(() => _unit = u ?? PlanDurationUnit.month),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          CustomTextField(
            controller: _price,
            labelText: 'Price (Rs.)',
            icon: Icons.payments_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (_) => null,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Text(
                'Active',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const Spacer(),
              CustomSwitchWidget(
                value: _active,
                onChanged: (v) => setState(() => _active = v),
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
