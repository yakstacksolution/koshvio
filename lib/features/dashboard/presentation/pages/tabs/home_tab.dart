import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/theme/koshvio_theme.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../injection_container.dart';
import '../../../../auth/presentation/bloc/auth_bloc.dart';
import '../../../../auth/presentation/bloc/auth_state.dart';
import '../../../../inventory/domain/entities/product_entity.dart';
import '../../../../inventory/presentation/bloc/product/product_bloc.dart';
import '../../../../inventory/presentation/bloc/product/product_event.dart';
import '../../../../inventory/presentation/bloc/product/product_state.dart';
import '../../../../inventory/presentation/pages/add_edit_product_page.dart';
import '../../../../sales/domain/entities/sale_entity.dart';
import '../../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../../sales/presentation/pages/new_sale_page.dart';
import '../../../../sales/presentation/pages/sale_detail_page.dart';
import '../../../../shop/domain/entities/shop_entity.dart';
import '../../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../../shop/presentation/bloc/shop_state.dart';
import '../../../../shop/presentation/pages/create_shop_page.dart';

class HomeTab extends StatelessWidget {
  const HomeTab({super.key, required this.onSelectTab});

  final ValueChanged<int> onSelectTab;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ShopBloc, ShopState>(
      builder: (context, shopState) {
        if (shopState.status == ShopStatus.initial ||
            (shopState.status == ShopStatus.loading &&
                shopState.shops.isEmpty)) {
          return const SafeArea(
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final shop = shopState.activeShop;
        if (shop == null) {
          return _NoShopHome(
            onCreateShop: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const CreateShopPage())),
          );
        }

        return MultiBlocProvider(
          key: ValueKey(shop.id),
          providers: [
            BlocProvider(
              create: (_) => sl<ProductBloc>()
                ..add(LoadProductsRequested(ProductFilter(shopId: shop.id))),
            ),
            BlocProvider(
              create: (_) => sl<SalesBloc>()..add(LoadSalesRequested(shop.id)),
            ),
          ],
          child: _HomeBusinessView(shop: shop, onSelectTab: onSelectTab),
        );
      },
    );
  }
}

class _HomeBusinessView extends StatelessWidget {
  const _HomeBusinessView({required this.shop, required this.onSelectTab});

  final ShopEntity shop;
  final ValueChanged<int> onSelectTab;

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Future<void> _refresh(BuildContext context) async {
    context.read<ProductBloc>().add(
      LoadProductsRequested(ProductFilter(shopId: shop.id)),
    );
    context.read<SalesBloc>().add(LoadSalesRequested(shop.id));
  }

  Future<void> _openNewSale(BuildContext context) async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const NewSalePage()));
    if (saved == true && context.mounted) {
      await _refresh(context);
    }
  }

  Future<void> _openAddProduct(BuildContext context) async {
    final saved = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const AddEditProductPage()));
    if (saved == true && context.mounted) {
      context.read<ProductBloc>().add(
        LoadProductsRequested(ProductFilter(shopId: shop.id)),
      );
    }
  }

  Future<void> _openSale(BuildContext context, SaleEntity sale) async {
    final changed = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => SaleDetailPage(sale: sale)));
    if (changed == true && context.mounted) {
      context.read<SalesBloc>().add(LoadSalesRequested(shop.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = context.watch<AuthBloc>().state;
    final user = authState is Authenticated ? authState.user : null;
    final firstName = (user?.displayName ?? '').trim().split(' ').first;
    final displayName = firstName.isEmpty ? 'there' : firstName;

    return SafeArea(
      bottom: false,
      child: BlocBuilder<ProductBloc, ProductState>(
        builder: (context, productState) {
          return BlocBuilder<SalesBloc, SalesState>(
            builder: (context, salesState) {
              final summary = _HomeSummary(
                products: productState.products,
                sales: salesState.sales,
              );
              final initiallyLoading =
                  (productState.status == ProductStatus.loading &&
                      productState.products.isEmpty) ||
                  (salesState.status == SalesStatus.loading &&
                      salesState.sales.isEmpty);

              return RefreshIndicator(
                onRefresh: () => _refresh(context),
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                      sliver: SliverList.list(
                        children: [
                          _HomeHeader(
                            greeting: _greeting,
                            name: displayName,
                            email: user?.email ?? '',
                            photoUrl: user?.photoUrl,
                            shop: shop,
                            onProfileTap: () => onSelectTab(4),
                          ),
                          const SizedBox(height: 20),
                          if (initiallyLoading)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 10),
                              child: LinearProgressIndicator(
                                minHeight: 2,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(2),
                                ),
                              ),
                            ),
                          _PerformanceCard(summary: summary),
                          const SizedBox(height: 22),
                          const _SectionTitle(
                            title: 'Quick actions',
                            subtitle: 'Everything you use most',
                          ),
                          const SizedBox(height: 12),
                          _QuickActions(
                            onNewSale: () => _openNewSale(context),
                            onAddProduct: () => _openAddProduct(context),
                            onInventory: () => onSelectTab(2),
                            onSales: () => onSelectTab(3),
                          ),
                          const SizedBox(height: 26),
                          const _SectionTitle(
                            title: 'Revenue trend',
                            subtitle: 'Daily sales over the last 7 days',
                          ),
                          const SizedBox(height: 12),
                          _RevenueTrendCard(summary: summary),
                          const SizedBox(height: 26),
                          const _SectionTitle(
                            title: 'Business overview',
                            subtitle: 'Key operational balances',
                          ),
                          const SizedBox(height: 12),
                          _OverviewGrid(summary: summary),
                          if (summary.totalProducts > 0) ...[
                            const SizedBox(height: 14),
                            _InventoryHealthCard(summary: summary),
                          ],
                          if (summary.alertProducts.isNotEmpty) ...[
                            const SizedBox(height: 26),
                            _SectionTitle(
                              title: 'Stock attention',
                              subtitle:
                                  '${summary.alertProducts.length} items need action',
                              actionLabel: 'View all',
                              onAction: () => onSelectTab(2),
                            ),
                            const SizedBox(height: 12),
                            _StockAttentionCard(
                              products: summary.alertProducts.take(3).toList(),
                              onViewInventory: () => onSelectTab(2),
                            ),
                          ],
                          const SizedBox(height: 24),
                          _SectionTitle(
                            title: 'Recent sales',
                            subtitle: 'Latest completed transactions',
                            actionLabel: summary.recentSales.isEmpty
                                ? null
                                : 'View all',
                            onAction: summary.recentSales.isEmpty
                                ? null
                                : () => onSelectTab(1),
                          ),
                          const SizedBox(height: 12),
                          _RecentSalesCard(
                            sales: summary.recentSales,
                            onNewSale: () => _openNewSale(context),
                            onSaleTap: (sale) => _openSale(context, sale),
                          ),
                          if (productState.status == ProductStatus.failure ||
                              salesState.status == SalesStatus.failure) ...[
                            const SizedBox(height: 14),
                            _RefreshNotice(onRetry: () => _refresh(context)),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _HomeSummary {
  _HomeSummary({
    required List<ProductEntity> products,
    required List<SaleEntity> sales,
  }) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final tomorrow = todayStart.add(const Duration(days: 1));
    final weekStart = todayStart.subtract(const Duration(days: 6));
    final activeSales = sales.where((sale) => !sale.isVoided).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final todaySales = activeSales.where((sale) {
      final date = sale.createdAt.toLocal();
      return !date.isBefore(todayStart) && date.isBefore(tomorrow);
    }).toList();
    final weekSales = activeSales.where((sale) {
      final date = sale.createdAt.toLocal();
      return !date.isBefore(weekStart) && date.isBefore(tomorrow);
    }).toList();
    final activeProducts = products
        .where((product) => product.isActive)
        .toList();

    todayRevenue = todaySales.fold(0, (sum, sale) => sum + sale.netSales);
    todayProfit = todaySales.fold(0, (sum, sale) => sum + sale.grossProfit);
    todayOrders = todaySales.length;
    todayItems = todaySales.fold(0, (sum, sale) => sum + sale.quantitySold);
    weekRevenue = weekSales.fold(0, (sum, sale) => sum + sale.netSales);
    weekOrders = weekSales.length;
    inventoryValue = activeProducts.fold(
      0,
      (sum, product) => sum + product.stockValue,
    );
    totalProducts = activeProducts.length;
    outstanding = activeSales.fold(0, (sum, sale) => sum + sale.balanceDue);
    inStockProducts = activeProducts
        .where((product) => product.stockStatus == StockStatus.inStock)
        .length;
    lowStockProducts = activeProducts
        .where((product) => product.stockStatus == StockStatus.low)
        .length;
    outOfStockProducts = activeProducts
        .where((product) => product.stockStatus == StockStatus.outOfStock)
        .length;
    dailyRevenue = List.generate(7, (index) {
      final day = weekStart.add(Duration(days: index));
      final nextDay = day.add(const Duration(days: 1));
      final revenue = activeSales
          .where((sale) {
            final date = sale.createdAt.toLocal();
            return !date.isBefore(day) && date.isBefore(nextDay);
          })
          .fold<double>(0, (sum, sale) => sum + sale.netSales);
      return _DailyRevenue(day: day, revenue: revenue);
    });
    alertProducts =
        activeProducts
            .where((product) => product.stockStatus != StockStatus.inStock)
            .toList()
          ..sort((a, b) {
            if (a.stockStatus == b.stockStatus) {
              return a.currentStock.compareTo(b.currentStock);
            }
            return a.stockStatus == StockStatus.outOfStock ? -1 : 1;
          });
    recentSales = activeSales.take(4).toList();
  }

  late final double todayRevenue;
  late final double todayProfit;
  late final int todayOrders;
  late final double todayItems;
  late final double weekRevenue;
  late final int weekOrders;
  late final double inventoryValue;
  late final int totalProducts;
  late final double outstanding;
  late final int inStockProducts;
  late final int lowStockProducts;
  late final int outOfStockProducts;
  late final List<_DailyRevenue> dailyRevenue;
  late final List<ProductEntity> alertProducts;
  late final List<SaleEntity> recentSales;

  double get profitMargin =>
      todayRevenue <= 0 ? 0 : (todayProfit / todayRevenue) * 100;

  double get healthyStockRatio =>
      totalProducts == 0 ? 0 : inStockProducts / totalProducts;

  double get averageOrderValue =>
      weekOrders == 0 ? 0 : weekRevenue / weekOrders;
}

class _DailyRevenue {
  const _DailyRevenue({required this.day, required this.revenue});

  final DateTime day;
  final double revenue;
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.name,
    required this.email,
    required this.photoUrl,
    required this.shop,
    required this.onProfileTap,
  });

  final String greeting;
  final String name;
  final String email;
  final String? photoUrl;
  final ShopEntity shop;
  final VoidCallback onProfileTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasPhoto = photoUrl != null && photoUrl!.trim().isNotEmpty;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$greeting, $name',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.headingSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  const Icon(
                    Icons.storefront_rounded,
                    size: 15,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      shop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Material(
          color: AppColors.primaryLight,
          shape: const CircleBorder(),
          child: InkWell(
            onTap: onProfileTap,
            customBorder: const CircleBorder(),
            child: CircleAvatar(
              radius: 23,
              backgroundColor: Colors.transparent,
              foregroundImage: hasPhoto ? NetworkImage(photoUrl!) : null,
              child: hasPhoto
                  ? null
                  : Text(
                      initialsFrom(name, email),
                      style: textTheme.bodyTextMedium?.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PerformanceCard extends StatelessWidget {
  const _PerformanceCard({required this.summary});

  final _HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final profitPositive = summary.todayProfit >= 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  size: 20,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Today’s summary',
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Live business performance',
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Live',
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Net sales',
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 3),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Text(
                  formatCurrency(summary.todayRevenue),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headingLarge?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                  ),
                ),
              ),
              if (summary.todayRevenue > 0)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text(
                    '${summary.profitMargin.toStringAsFixed(1)}% margin',
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 19),
          Container(height: 1, color: AppColors.border),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _PerformanceMetric(
                  label: profitPositive ? 'Gross profit' : 'Gross loss',
                  value: formatCurrency(summary.todayProfit),
                  valueColor: profitPositive
                      ? AppColors.primaryDark
                      : AppColors.danger,
                ),
              ),
              const _PerformanceDivider(),
              Expanded(
                child: _PerformanceMetric(
                  label: 'Orders',
                  value: '${summary.todayOrders}',
                ),
              ),
              const _PerformanceDivider(),
              Expanded(
                child: _PerformanceMetric(
                  label: 'Items sold',
                  value: _formatQuantity(summary.todayItems),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PerformanceMetric extends StatelessWidget {
  const _PerformanceMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMiniSubTitle?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyTextSmall?.copyWith(
            color: valueColor ?? AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _PerformanceDivider extends StatelessWidget {
  const _PerformanceDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 32,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: AppColors.border,
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions({
    required this.onNewSale,
    required this.onAddProduct,
    required this.onInventory,
    required this.onSales,
  });

  final VoidCallback onNewSale;
  final VoidCallback onAddProduct;
  final VoidCallback onInventory;
  final VoidCallback onSales;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _QuickAction(
              icon: Icons.add_shopping_cart_rounded,
              label: 'New sale',
              color: AppColors.primaryDark,
              background: AppColors.primaryLight,
              onTap: onNewSale,
            ),
          ),
          const _ActionDivider(),
          Expanded(
            child: _QuickAction(
              icon: Icons.add_box_outlined,
              label: 'Add item',
              color: AppColors.textPrimary,
              background: const Color(0xFFF1F5F9),
              onTap: onAddProduct,
            ),
          ),
          const _ActionDivider(),
          Expanded(
            child: _QuickAction(
              icon: Icons.inventory_2_outlined,
              label: 'Inventory',
              color: AppColors.textPrimary,
              background: const Color(0xFFF1F5F9),
              onTap: onInventory,
            ),
          ),
          const _ActionDivider(),
          Expanded(
            child: _QuickAction(
              icon: Icons.analytics_outlined,
              label: 'Reports',
              color: AppColors.textPrimary,
              background: const Color(0xFFF1F5F9),
              onTap: onSales,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionDivider extends StatelessWidget {
  const _ActionDivider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 48, color: AppColors.border);
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(height: 7),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: textTheme.bodyMiniSubTitle?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RevenueTrendCard extends StatelessWidget {
  const _RevenueTrendCard({required this.summary});

  final _HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final values = summary.dailyRevenue;
    final maxRevenue = values.fold<double>(
      0,
      (maximum, item) => item.revenue > maximum ? item.revenue : maximum,
    );
    final average = summary.weekRevenue / 7;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatCurrency(summary.weekRevenue),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.headingSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '7-day revenue',
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatCurrency(average),
                      style: textTheme.bodyTextSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'daily average',
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 112,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final item in values)
                  Expanded(
                    child: _RevenueBar(
                      item: item,
                      maxRevenue: maxRevenue,
                      isToday: _isToday(item.day),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RevenueBar extends StatelessWidget {
  const _RevenueBar({
    required this.item,
    required this.maxRevenue,
    required this.isToday,
  });

  final _DailyRevenue item;
  final double maxRevenue;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final ratio = maxRevenue <= 0 ? 0.0 : item.revenue / maxRevenue;
    final barHeight = item.revenue <= 0 ? 4.0 : 18 + (ratio * 58);
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Tooltip(
          message: formatCurrency(item.revenue),
          child: Container(
            width: 17,
            height: barHeight,
            decoration: BoxDecoration(
              color: isToday
                  ? AppColors.primary
                  : AppColors.primary.withValues(alpha: 0.2),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(5),
              ),
            ),
          ),
        ),
        const SizedBox(height: 9),
        Text(
          _weekdayLabel(item.day),
          style: textTheme.bodyMiniSubTitle?.copyWith(
            color: isToday ? AppColors.primaryDark : AppColors.textSecondary,
            fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _OverviewGrid extends StatelessWidget {
  const _OverviewGrid({required this.summary});

  final _HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 12) / 2;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: width,
              child: _OverviewCard(
                icon: Icons.receipt_long_outlined,
                color: const Color(0xFF2563EB),
                background: const Color(0xFFDBEAFE),
                label: 'Avg. order value',
                value: formatCurrency(summary.averageOrderValue),
              ),
            ),
            SizedBox(
              width: width,
              child: _OverviewCard(
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.savings,
                background: const Color(0xFFCCFBF1),
                label: 'Stock value',
                value: formatCurrency(summary.inventoryValue),
              ),
            ),
            SizedBox(
              width: width,
              child: _OverviewCard(
                icon: Icons.inventory_2_outlined,
                color: const Color(0xFF7C3AED),
                background: const Color(0xFFEDE9FE),
                label: 'Active products',
                value: '${summary.totalProducts}',
              ),
            ),
            SizedBox(
              width: width,
              child: _OverviewCard(
                icon: Icons.schedule_rounded,
                color: AppColors.warning,
                background: const Color(0xFFFEF3C7),
                label: 'Payment due',
                value: formatCurrency(summary.outstanding),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _InventoryHealthCard extends StatelessWidget {
  const _InventoryHealthCard({required this.summary});

  final _HomeSummary summary;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final healthyPercent = (summary.healthyStockRatio * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Inventory health',
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$healthyPercent% of products are well stocked',
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$healthyPercent%',
                style: textTheme.headingSubTitle?.copyWith(
                  color: healthyPercent >= 70
                      ? AppColors.primaryDark
                      : AppColors.warning,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(5),
            child: LinearProgressIndicator(
              value: summary.healthyStockRatio,
              minHeight: 7,
              color: healthyPercent >= 70
                  ? AppColors.primary
                  : AppColors.warning,
              backgroundColor: const Color(0xFFF1F5F9),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _HealthLegend(
                  color: AppColors.primary,
                  label: 'In stock',
                  count: summary.inStockProducts,
                ),
              ),
              Expanded(
                child: _HealthLegend(
                  color: AppColors.warning,
                  label: 'Low',
                  count: summary.lowStockProducts,
                ),
              ),
              Expanded(
                child: _HealthLegend(
                  color: AppColors.danger,
                  label: 'Out',
                  count: summary.outOfStockProducts,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HealthLegend extends StatelessWidget {
  const _HealthLegend({
    required this.color,
    required this.label,
    required this.count,
  });

  final Color color;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            '$label $count',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMiniSubTitle?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _OverviewCard extends StatelessWidget {
  const _OverviewCard({
    required this.icon,
    required this.color,
    required this.background,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyTextMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMiniSubTitle?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: textTheme.headingSubTitle?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel!,
              style: textTheme.bodyTextSmall?.copyWith(
                color: AppColors.primaryDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}

class _StockAttentionCard extends StatelessWidget {
  const _StockAttentionCard({
    required this.products,
    required this.onViewInventory,
  });

  final List<ProductEntity> products;
  final VoidCallback onViewInventory;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < products.length; index++) ...[
            _StockRow(product: products[index], onTap: onViewInventory),
            if (index != products.length - 1)
              const Divider(height: 1, indent: 62, endIndent: 14),
          ],
        ],
      ),
    );
  }
}

class _StockRow extends StatelessWidget {
  const _StockRow({required this.product, required this.onTap});

  final ProductEntity product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final outOfStock = product.stockStatus == StockStatus.outOfStock;
    final color = outOfStock ? AppColors.danger : AppColors.warning;
    final background = outOfStock
        ? AppColors.cashOutLight
        : const Color(0xFFFEF3C7);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  outOfStock
                      ? Icons.remove_shopping_cart_outlined
                      : Icons.inventory_outlined,
                  size: 19,
                  color: color,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      product.sku,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  outOfStock
                      ? 'Out of stock'
                      : '${_formatQuantity(product.currentStock)} left',
                  style: textTheme.bodyMiniSubTitle?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentSalesCard extends StatelessWidget {
  const _RecentSalesCard({
    required this.sales,
    required this.onNewSale,
    required this.onSaleTap,
  });

  final List<SaleEntity> sales;
  final VoidCallback onNewSale;
  final ValueChanged<SaleEntity> onSaleTap;

  @override
  Widget build(BuildContext context) {
    if (sales.isEmpty) {
      return _EmptySales(onNewSale: onNewSale);
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (var index = 0; index < sales.length; index++) ...[
            _SaleRow(sale: sales[index], onTap: () => onSaleTap(sales[index])),
            if (index != sales.length - 1)
              const Divider(height: 1, indent: 62, endIndent: 14),
          ],
        ],
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({required this.sale, required this.onTap});

  final SaleEntity sale;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final isPaid = sale.balanceDue <= 0;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  size: 19,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.customerName?.trim().isNotEmpty == true
                          ? sale.customerName!
                          : sale.saleNumber,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_relativeSaleTime(sale.createdAt)} • '
                      '${_formatQuantity(sale.quantitySold)} items',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.textSecondary,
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
                    formatCurrency(sale.totalAmount),
                    style: textTheme.bodyTextSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    isPaid ? 'Paid' : 'Due ${formatCurrency(sale.balanceDue)}',
                    style: textTheme.bodyMiniSubTitle?.copyWith(
                      color: isPaid ? AppColors.successDark : AppColors.warning,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySales extends StatelessWidget {
  const _EmptySales({required this.onNewSale});

  final VoidCallback onNewSale;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.point_of_sale_rounded,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Ready for your first sale',
            style: textTheme.bodyTextMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Completed sales and profit will appear here.',
            textAlign: TextAlign.center,
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: onNewSale,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Create sale'),
          ),
        ],
      ),
    );
  }
}

class _RefreshNotice extends StatelessWidget {
  const _RefreshNotice({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF3C7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 18,
            color: AppColors.warning,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Some dashboard data could not be refreshed.',
              style: textTheme.bodyTextSmall?.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
          ),
          TextButton(onPressed: onRetry, child: const Text('Retry')),
        ],
      ),
    );
  }
}

class _NoShopHome extends StatelessWidget {
  const _NoShopHome({required this.onCreateShop});

  final VoidCallback onCreateShop;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: const Icon(
                  Icons.storefront_rounded,
                  size: 40,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Build your business home',
                textAlign: TextAlign.center,
                style: textTheme.headingSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Create a shop to manage products, make sales, and track '
                'profit from one clear dashboard.',
                textAlign: TextAlign.center,
                style: textTheme.bodyTextMedium?.copyWith(
                  color: AppColors.textSecondary,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: onCreateShop,
                icon: const Icon(Icons.add_business_rounded),
                label: const Text('Create your shop'),
                style: FilledButton.styleFrom(minimumSize: const Size(190, 52)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatQuantity(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2);
}

String _relativeSaleTime(DateTime value) {
  final date = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final saleDay = DateTime(date.year, date.month, date.day);
  final difference = today.difference(saleDay).inDays;
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  final minute = date.minute.toString().padLeft(2, '0');
  final period = date.hour < 12 ? 'AM' : 'PM';
  if (difference == 0) return 'Today, $hour:$minute $period';
  if (difference == 1) return 'Yesterday';
  return formatShortDate(date);
}

bool _isToday(DateTime date) {
  final now = DateTime.now();
  return date.year == now.year &&
      date.month == now.month &&
      date.day == now.day;
}

String _weekdayLabel(DateTime date) {
  const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return labels[date.weekday - 1];
}
