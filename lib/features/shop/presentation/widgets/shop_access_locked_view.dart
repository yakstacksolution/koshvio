import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../admin/domain/entities/subscription.dart';
import '../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../auth/presentation/bloc/auth_event.dart';
import '../../domain/entities/shop_entity.dart';
import '../bloc/shop_bloc.dart';
import '../bloc/shop_event.dart';
import '../pages/shop_subscription_plan_page.dart';

/// Shown when the active shop has been blocked or suspended by the platform
/// admin. All business features are gated behind this screen and data sync is
/// paused until the shop is reactivated.
class ShopAccessLockedView extends StatefulWidget {
  const ShopAccessLockedView({super.key, required this.shop});

  final ShopEntity shop;

  @override
  State<ShopAccessLockedView> createState() => _ShopAccessLockedViewState();
}

class _ShopAccessLockedViewState extends State<ShopAccessLockedView> {
  Timer? _statusTimer;

  @override
  void initState() {
    super.initState();
    _scheduleStatusRefresh();
  }

  @override
  void didUpdateWidget(covariant ShopAccessLockedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shop.id != widget.shop.id ||
        oldWidget.shop.status != widget.shop.status ||
        oldWidget.shop.subscription.status != widget.shop.subscription.status) {
      _scheduleStatusRefresh();
    }
  }

  @override
  void dispose() {
    _statusTimer?.cancel();
    super.dispose();
  }

  void _scheduleStatusRefresh() {
    _statusTimer?.cancel();
    final subscriptionStatus = widget.shop.subscription.effectiveStatus(
      DateTime.now(),
    );
    final shouldPoll =
        widget.shop.status == 'pending' ||
        (widget.shop.isActive &&
            subscriptionStatus == SubscriptionStatus.pending);
    if (!shouldPoll) return;
    _statusTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      context.read<ShopBloc>().add(const LoadUserShopsRequested());
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final shop = widget.shop;
    final subscriptionStatus = shop.subscription.effectiveStatus(
      DateTime.now(),
    );
    final isShopPending = shop.status == 'pending';
    final isBlocked = shop.status == 'blocked';
    final isSubscriptionPending =
        shop.isActive && subscriptionStatus == SubscriptionStatus.pending;
    final isExpired =
        shop.isActive && subscriptionStatus == SubscriptionStatus.expired;
    final accent = isShopPending || isSubscriptionPending
        ? AppColors.primary
        : (isBlocked ? AppColors.danger : AppColors.warning);
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isShopPending || isSubscriptionPending
                        ? Icons.hourglass_top_rounded
                        : (isExpired
                              ? Icons.event_busy_rounded
                              : (isBlocked
                                    ? Icons.block_rounded
                                    : Icons.pause_circle_rounded)),
                    size: 56,
                    color: accent,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  isShopPending
                      ? 'Verification pending'
                      : (isSubscriptionPending
                            ? 'Renewal pending'
                            : (isExpired
                                  ? 'Subscription expired'
                                  : (isBlocked
                                        ? 'Account blocked'
                                        : 'Account suspended'))),
                  style: textTheme.headingMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 10),
                Text(
                  isShopPending
                      ? '"${shop.name}" and its payment proof were submitted successfully. '
                            'You can use the shop after a super admin verifies it.'
                      : isSubscriptionPending
                      ? 'Your renewal payment proof is waiting for super admin verification.'
                      : isExpired
                      ? 'Renew your subscription to continue using inventory, sales and reports.'
                      : '"${shop.name}" has been ${isBlocked ? 'blocked' : 'suspended'}. '
                            'Access to inventory, sales and reports is currently disabled.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyTextMedium?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
                if (shop.statusReason != null &&
                    shop.statusReason!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.card,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Text(
                      'Reason: ${shop.statusReason}',
                      textAlign: TextAlign.center,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.support_agent_rounded,
                        color: AppColors.primaryDark,
                      ),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          isShopPending || isSubscriptionPending
                              ? 'Review usually completes after payment verification.'
                              : isExpired
                              ? 'Choose a plan and upload payment proof to renew.'
                              : 'Please contact support for assistance.',
                          style: textTheme.bodyTextMedium?.copyWith(
                            color: AppColors.primaryDark,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                if (isShopPending || isSubscriptionPending) ...[
                  FilledButton.icon(
                    onPressed: () => context.read<ShopBloc>().add(
                      const LoadUserShopsRequested(),
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Check status'),
                  ),
                  const SizedBox(height: 10),
                ],
                if (isExpired) ...[
                  FilledButton.icon(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ShopSubscriptionPlanPage(
                          name: shop.name,
                          category: shop.category,
                          shopType: shop.shopType,
                          address: shop.address,
                          phone: shop.phone,
                          registrationNumber: shop.registrationNumber,
                          panVatNumber: shop.panVatNumber ?? '',
                          logoUrl: shop.logoUrl,
                          renewalShop: shop,
                        ),
                      ),
                    ),
                    icon: const Icon(Icons.workspace_premium_rounded, size: 18),
                    label: const Text('Renew subscription'),
                  ),
                  const SizedBox(height: 10),
                ],
                TextButton.icon(
                  onPressed: () =>
                      context.read<AuthBloc>().add(SignOutRequested()),
                  icon: const Icon(Icons.logout_rounded, size: 18),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
