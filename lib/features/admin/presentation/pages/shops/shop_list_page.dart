import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../core/widgets/custom_dropdown.dart';
import '../../../../../injection_container.dart';
import '../../../domain/entities/admin_shop.dart';
import '../../../domain/entities/subscription.dart';
import '../../cubit/shop_mgmt_cubit.dart';
import '../../widgets/admin_widgets.dart';
import 'shop_detail_page.dart';

Color shopStatusColor(ShopAccessStatus status) => switch (status) {
  ShopAccessStatus.pending => AppColors.warning,
  ShopAccessStatus.active => AppColors.success,
  ShopAccessStatus.blocked => AppColors.danger,
  ShopAccessStatus.suspended => AppColors.warning,
};

Color subscriptionColor(SubscriptionStatus status) => switch (status) {
  SubscriptionStatus.active => AppColors.success,
  SubscriptionStatus.expired => AppColors.danger,
  SubscriptionStatus.pending => AppColors.warning,
  SubscriptionStatus.none => AppColors.muted,
};

String subscriptionLabel(SubscriptionStatus status) => switch (status) {
  SubscriptionStatus.active => 'Active',
  SubscriptionStatus.expired => 'Expired',
  SubscriptionStatus.pending => 'Pending',
  SubscriptionStatus.none => 'No plan',
};

const _allShopStatuses = 'All statuses';
const _allSubscriptionStatuses = 'All Plans';

const _shopStatusFilterItems = <String>[
  _allShopStatuses,
  'Pending',
  'Approved',
  'Blocked',
  'Suspended',
];

const _subscriptionFilterItems = <String>[
  _allSubscriptionStatuses,
  'Active',
  'Expired',
  'Pending',
  'No plan',
];

String _shopStatusFilterLabel(ShopAccessStatus? status) => switch (status) {
  null => _allShopStatuses,
  ShopAccessStatus.pending => 'Pending',
  ShopAccessStatus.active => 'Approved',
  ShopAccessStatus.blocked => 'Blocked',
  ShopAccessStatus.suspended => 'Suspended',
};

ShopAccessStatus? _shopStatusFromFilterLabel(String? value) => switch (value) {
  'Pending' => ShopAccessStatus.pending,
  'Approved' => ShopAccessStatus.active,
  'Blocked' => ShopAccessStatus.blocked,
  'Suspended' => ShopAccessStatus.suspended,
  _ => null,
};

String _subscriptionFilterLabel(SubscriptionStatus? status) => switch (status) {
  null => _allSubscriptionStatuses,
  SubscriptionStatus.active => 'Active',
  SubscriptionStatus.expired => 'Expired',
  SubscriptionStatus.pending => 'Pending',
  SubscriptionStatus.none => 'No plan',
};

SubscriptionStatus? _subscriptionFromFilterLabel(String? value) =>
    switch (value) {
      'Active' => SubscriptionStatus.active,
      'Expired' => SubscriptionStatus.expired,
      'Pending' => SubscriptionStatus.pending,
      'No plan' => SubscriptionStatus.none,
      _ => null,
    };

class ShopListPage extends StatelessWidget {
  const ShopListPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ShopMgmtCubit>()..load(),
      child: const _ShopListView(),
    );
  }
}

class _ShopListView extends StatelessWidget {
  const _ShopListView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: CustomAppBar(
        title: 'Shops',
        backgroundColor: adminScaffold(context),
      ),
      body: BlocBuilder<ShopMgmtCubit, ShopMgmtState>(
        builder: (context, state) {
          final cubit = context.read<ShopMgmtCubit>();
          return Column(
            children: [
              _FilterBar(state: state),
              _ShopSummary(state: state),
              Expanded(
                child: Builder(
                  builder: (context) {
                    if (state.loading && state.shops.isEmpty) {
                      return const AdminLoading();
                    }
                    if (state.error != null && state.shops.isEmpty) {
                      return AdminErrorState(
                        message: state.error!,
                        onRetry: cubit.load,
                      );
                    }
                    final shops = state.visibleShops;
                    if (shops.isEmpty) {
                      return const AdminEmptyState(
                        icon: Icons.storefront_outlined,
                        title: 'No shops found',
                        subtitle: 'Try adjusting your search or filters.',
                      );
                    }
                    return RefreshIndicator(
                      onRefresh: cubit.load,
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                        itemCount: shops.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (_, i) => _ShopTile(shop: shops[i]),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FilterBar extends StatefulWidget {
  const _FilterBar({required this.state});
  final ShopMgmtState state;

  @override
  State<_FilterBar> createState() => _FilterBarState();
}

class _FilterBarState extends State<_FilterBar> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: widget.state.filter.query);
  }

  @override
  void didUpdateWidget(covariant _FilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final query = widget.state.filter.query;
    if (query != _searchController.text) {
      _searchController.text = query;
      _searchController.selection = TextSelection.collapsed(
        offset: _searchController.text.length,
      );
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ShopMgmtCubit>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: adminCardColor(context),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: adminBorderColor(context)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: TextField(
              controller: _searchController,
              onChanged: cubit.setQuery,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search shops',
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: widget.state.filter.query.trim().isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => cubit.setQuery(''),
                      ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 13,
                ),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: CustomDropdown<String>(
                  labelText: 'Shop status',
                  hintText: 'Status',
                  icon: Icons.verified_user_outlined,
                  isRequired: false,
                  value: _shopStatusFilterLabel(widget.state.filter.status),
                  items: _shopStatusFilterItems,
                  onChanged: (value) =>
                      cubit.setStatusFilter(_shopStatusFromFilterLabel(value)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CustomDropdown<String>(
                  labelText: 'Plan status',
                  hintText: 'Plan',
                  icon: Icons.workspace_premium_outlined,
                  isRequired: false,
                  value: _subscriptionFilterLabel(
                    widget.state.filter.subscription,
                  ),
                  items: _subscriptionFilterItems,
                  onChanged: (value) => cubit.setSubscriptionFilter(
                    _subscriptionFromFilterLabel(value),
                  ),
                ),
              ),
            ],
          ),
          if (widget.state.filter.status != null ||
              widget.state.filter.subscription != null ||
              widget.state.filter.query.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () {
                  cubit
                    ..setQuery('')
                    ..setStatusFilter(null)
                    ..setSubscriptionFilter(null);
                },
                icon: const Icon(Icons.filter_alt_off_outlined, size: 17),
                label: const Text('Clear filters'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ShopSummary extends StatelessWidget {
  const _ShopSummary({required this.state});
  final ShopMgmtState state;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final pending = state.shops
        .where((shop) => shop.status == ShopAccessStatus.pending)
        .length;
    final approved = state.shops
        .where((shop) => shop.status == ShopAccessStatus.active)
        .length;
    final expired = state.shops
        .where(
          (shop) =>
              shop.subscription.effectiveStatus(now) ==
              SubscriptionStatus.expired,
        )
        .length;

    return SizedBox(
      height: 40,
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        scrollDirection: Axis.horizontal,
        children: [
          _SummaryPill(label: 'Total', value: state.shops.length),
          const SizedBox(width: 8),
          _SummaryPill(
            label: 'Pending',
            value: pending,
            color: AppColors.warning,
          ),
          const SizedBox(width: 8),
          _SummaryPill(
            label: 'Approved',
            value: approved,
            color: AppColors.success,
          ),
          const SizedBox(width: 8),
          _SummaryPill(
            label: 'Expired',
            value: expired,
            color: AppColors.danger,
          ),
        ],
      ),
    );
  }
}

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.value,
    this.color = AppColors.primary,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Text(
            '$value',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: adminPrimaryText(context),
              fontWeight: FontWeight.w600,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _ShopTile extends StatelessWidget {
  const _ShopTile({required this.shop});
  final AdminShop shop;

  @override
  Widget build(BuildContext context) {
    final subStatus = shop.subscription.effectiveStatus(DateTime.now());
    final owner = shop.ownerName?.trim().isNotEmpty == true
        ? shop.ownerName!.trim()
        : shop.ownerEmail ?? 'Unknown owner';
    final location = shop.address.trim().isEmpty ? 'No address' : shop.address;
    final plan = shop.subscription.planLabel?.trim().isNotEmpty == true
        ? shop.subscription.planLabel!.trim()
        : 'No plan selected';
    return AdminCard(
      padding: const EdgeInsets.all(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              ShopDetailPage(shop: shop, cubit: context.read<ShopMgmtCubit>()),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 24,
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
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: adminPrimaryText(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      owner,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: adminMutedText(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(
                    label: shop.status.label,
                    color: shopStatusColor(shop.status),
                  ),
                  const SizedBox(height: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: adminMutedText(context),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _ShopMeta(icon: Icons.location_on_outlined, label: location),
              _ShopMeta(
                icon: Icons.category_outlined,
                label: shop.category.isEmpty ? 'Uncategorized' : shop.category,
              ),
              _ShopMeta(icon: Icons.workspace_premium_outlined, label: plan),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 13,
                color: adminMutedText(context),
              ),
              const SizedBox(width: 5),
              Text(
                formatShortDate(shop.createdAt),
                style: TextStyle(fontSize: 12, color: adminMutedText(context)),
              ),
              const Spacer(),
              StatusBadge(
                label: subscriptionLabel(subStatus),
                color: subscriptionColor(subStatus),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShopMeta extends StatelessWidget {
  const _ShopMeta({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 190),
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: adminScaffold(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: adminBorderColor(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: adminMutedText(context)),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: adminMutedText(context)),
            ),
          ),
        ],
      ),
    );
  }
}
