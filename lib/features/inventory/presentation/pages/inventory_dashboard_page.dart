import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../injection_container.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../domain/entities/product_entity.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../bloc/product/product_bloc.dart';
import '../bloc/product/product_event.dart';
import '../bloc/product/product_state.dart';
import '../inventory_context.dart';
import 'product_list_page.dart';

class InventoryDashboardPage extends StatelessWidget {
  const InventoryDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ShopBloc, ShopState>(
      builder: (context, shopState) {
        if (shopState.status == ShopStatus.loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final shop = shopState.activeShop;
        if (shop == null) {
          return const Scaffold(
            body: Center(child: Text('Create or select a shop first.')),
          );
        }

        final ctx = InventoryContext(
          businessId: shop.businessId,
          shopId: shop.id,
          shopName: shop.name,
        );
        return BlocProvider(
          key: ValueKey(shop.id),
          create: (_) =>
              sl<ProductBloc>()
                ..add(LoadProductsRequested(ProductFilter(shopId: ctx.shopId))),
          child: _DashboardView(ctx: ctx),
        );
      },
    );
  }
}

class _DashboardView extends StatelessWidget {
  const _DashboardView({required this.ctx});

  final InventoryContext ctx;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Inventory'),
        elevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
      ),
      body: BlocListener<InventoryRefreshCubit, InventoryRefreshState>(
        bloc: sl<InventoryRefreshCubit>(),
        listener: (context, refresh) {
          if (refresh.shopId == ctx.shopId) {
            context.read<ProductBloc>().add(
              LoadProductsRequested(ProductFilter(shopId: ctx.shopId)),
            );
          }
        },
        child: RefreshIndicator(
          onRefresh: () async => context.read<ProductBloc>().add(
            LoadProductsRequested(ProductFilter(shopId: ctx.shopId)),
          ),
          child: BlocBuilder<ProductBloc, ProductState>(
            builder: (context, state) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    ctx.shopName,
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _KpiGrid(state: state),
                  const SizedBox(height: 24),
                  Text(
                    'MANAGE',
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _ActionTile(
                    icon: Icons.inventory_2_outlined,
                    title: 'Products',
                    subtitle: '${state.products.length} items',
                    onTap: () => _push(context, const ProductListPage()),
                  ),
                  _ActionTile(
                    icon: Icons.warning_amber_rounded,
                    title: 'Low stock',
                    subtitle: '${state.lowStockCount} need reorder',
                    onTap: () => _push(
                      context,
                      const ProductListPage(
                        initialStockFilter: ProductStockFilter.low,
                      ),
                    ),
                  ),
                  _ActionTile(
                    icon: Icons.remove_shopping_cart_outlined,
                    title: 'Out of stock',
                    subtitle: '${state.outOfStockCount} items',
                    onTap: () => _push(
                      context,
                      const ProductListPage(
                        initialStockFilter: ProductStockFilter.outOfStock,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.state});

  final ProductState state;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.7,
      children: [
        _KpiTile(
          label: 'Products',
          value: '${state.products.length}',
          color: AppColors.primary,
          icon: Icons.inventory_2_outlined,
        ),
        _KpiTile(
          label: 'Stock value',
          value: state.totalStockValue.toStringAsFixed(0),
          color: AppColors.savings,
          icon: Icons.account_balance_wallet_outlined,
        ),
        _KpiTile(
          label: 'Low stock',
          value: '${state.lowStockCount}',
          color: AppColors.warning,
          icon: Icons.warning_amber_rounded,
        ),
        _KpiTile(
          label: 'Out of stock',
          value: '${state.outOfStockCount}',
          color: AppColors.danger,
          icon: Icons.remove_shopping_cart_outlined,
        ),
      ],
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 22),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: textTheme.headingSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                label,
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.primaryDark, size: 21),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: textTheme.bodyTextMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: textTheme.bodyTextSmall?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
