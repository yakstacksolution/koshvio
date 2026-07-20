import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../../admin/domain/entities/subscription_plan.dart';
import '../../domain/entities/shop_entity.dart';
import '../../domain/repositories/shop_repository.dart';
import 'shop_registration_payment_page.dart';

class ShopSubscriptionPlanPage extends StatefulWidget {
  const ShopSubscriptionPlanPage({
    super.key,
    required this.name,
    required this.category,
    required this.shopType,
    required this.address,
    required this.phone,
    required this.registrationNumber,
    this.logoUrl,
    this.renewalShop,
  });

  final String name;
  final String category;
  final String shopType;
  final String address;
  final String phone;
  final String registrationNumber;
  final String? logoUrl;
  final ShopEntity? renewalShop;

  bool get isRenewal => renewalShop != null;

  @override
  State<ShopSubscriptionPlanPage> createState() =>
      _ShopSubscriptionPlanPageState();
}

class _ShopSubscriptionPlanPageState extends State<ShopSubscriptionPlanPage> {
  late Future<List<SubscriptionPlan>> _plansFuture;
  SubscriptionPlan? _selectedPlan;

  @override
  void initState() {
    super.initState();
    _loadPlans();
  }

  void _loadPlans() {
    _plansFuture = sl<ShopRepository>().getRegistrationPlans().then(
      (result) => result.fold(
        (failure) => throw Exception(failure.message),
        (plans) => plans,
      ),
    );
  }

  DateTime _projectedExpiry(SubscriptionPlan plan) {
    final now = DateTime.now();
    final targetMonth = now.month - 1 + plan.durationMonths;
    final year = now.year + targetMonth ~/ 12;
    final month = targetMonth % 12 + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, now.day.clamp(1, lastDay));
  }

  Future<void> _continue(SubscriptionPlan plan) async {
    final shop = await Navigator.of(context).push<ShopEntity>(
      MaterialPageRoute(
        builder: (_) => ShopRegistrationPaymentPage(
          name: widget.name,
          category: widget.category,
          shopType: widget.shopType,
          address: widget.address,
          phone: widget.phone,
          registrationNumber: widget.registrationNumber,
          logoUrl: widget.logoUrl,
          plan: plan,
          renewalShop: widget.renewalShop,
        ),
      ),
    );
    if (shop != null && mounted) Navigator.of(context).pop(shop);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(
          widget.isRenewal ? 'Renew subscription' : 'Choose subscription',
        ),
        backgroundColor: AppColors.background,
      ),
      body: FutureBuilder<List<SubscriptionPlan>>(
        future: _plansFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final plans = snapshot.data ?? const <SubscriptionPlan>[];
          if (snapshot.hasError || plans.isEmpty) {
            return _PlansUnavailable(
              onRetry: () => setState(_loadPlans),
              hasError: snapshot.hasError,
            );
          }

          return SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                    children: [
                      Text(
                        widget.isRenewal
                            ? 'Select a renewal plan'
                            : 'Select a plan for ${widget.name}',
                        style: textTheme.headingSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        widget.isRenewal
                            ? 'Your renewal starts after super admin verifies the payment proof.'
                            : 'Your subscription begins after admin approval. The expiry date is calculated from that approval date.',
                        style: textTheme.bodyTextMedium?.copyWith(
                          color: AppColors.textSecondary,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 20),
                      for (final plan in plans) ...[
                        _PlanOption(
                          plan: plan,
                          selected: _selectedPlan?.id == plan.id,
                          projectedExpiry: _projectedExpiry(plan),
                          onTap: () => setState(() => _selectedPlan = plan),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                  decoration: const BoxDecoration(
                    color: AppColors.card,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _selectedPlan == null
                          ? null
                          : () => _continue(_selectedPlan!),
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Continue to payment'),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PlanOption extends StatelessWidget {
  const _PlanOption({
    required this.plan,
    required this.selected,
    required this.projectedExpiry,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final bool selected;
  final DateTime projectedExpiry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? AppColors.primary : AppColors.textSecondary,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          plan.label,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        formatCurrency(plan.price),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text('${plan.durationMonths} month(s)'),
                  const SizedBox(height: 4),
                  Text(
                    'Projected expiry: ${formatShortDate(projectedExpiry)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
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

class _PlansUnavailable extends StatelessWidget {
  const _PlansUnavailable({required this.onRetry, required this.hasError});

  final VoidCallback onRetry;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.workspace_premium_outlined, size: 56),
            const SizedBox(height: 16),
            Text(
              hasError
                  ? 'Subscription plans could not be loaded.'
                  : 'No subscription plans are available.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
