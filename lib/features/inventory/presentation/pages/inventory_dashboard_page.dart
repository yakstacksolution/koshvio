import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/pagination/paginated.dart';
import '../../../../injection_container.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/entities/stock_movement_entity.dart';
import '../../domain/repositories/inventory_ledger_repository.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../bloc/product/product_bloc.dart';
import '../bloc/product/product_event.dart';
import '../bloc/product/product_state.dart';
import '../../../purchases/presentation/pages/purchases_page.dart';
import '../../../purchases/domain/repositories/purchase_repository.dart';
import '../inventory_context.dart';
import 'product_list_page.dart';
import 'stock_movement_page.dart';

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
        actions: [
          IconButton(
            tooltip: 'Purchases (stock-in)',
            icon: const Icon(Icons.local_shipping_outlined),
            onPressed: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const PurchasesPage())),
          ),
        ],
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
                  const SizedBox(height: 16),
                  _RecentMovements(shopId: ctx.shopId),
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
                    icon: Icons.local_shipping_outlined,
                    title: 'Purchases',
                    subtitle: 'Drafts, posted stock-in, returns & payments',
                    onTap: () => _push(context, const PurchasesPage()),
                  ),
                  _ActionTile(
                    icon: Icons.history_rounded,
                    title: 'Stock movements',
                    subtitle: 'Audited inventory ledger',
                    onTap: () => _push(context, const StockMovementPage()),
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

class _RecentMovements extends StatefulWidget {
  const _RecentMovements({required this.shopId});

  final String shopId;

  @override
  State<_RecentMovements> createState() => _RecentMovementsState();
}

class _RecentMovementsState extends State<_RecentMovements> {
  List<StockMovementEntity> _movements = const [];
  int _drafts = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await sl<InventoryLedgerRepository>().getMovements(
      shopId: widget.shopId,
      limit: 3,
    );
    final purchases = await sl<PurchaseRepository>().getPurchases(
      widget.shopId,
      page: const PageQuery(limit: 100),
    );
    if (!mounted) return;
    result.fold((_) {}, (movements) => setState(() => _movements = movements));
    purchases.fold(
      (_) {},
      (page) => setState(
        () => _drafts = page.items.where((p) => p.status == 'draft').length,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_movements.isEmpty && _drafts == 0) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RECENT MOVEMENTS',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 10,
              letterSpacing: 0.7,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 10),
          if (_drafts > 0) ...[
            Row(
              children: [
                const Icon(
                  Icons.edit_note_rounded,
                  size: 18,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$_drafts pending purchase draft${_drafts == 1 ? '' : 's'}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            if (_movements.isNotEmpty)
              const Divider(height: 20, color: AppColors.border),
          ],
          for (var index = 0; index < _movements.length; index++) ...[
            Row(
              children: [
                Icon(
                  _movements[index].quantityDelta >= 0
                      ? Icons.add_circle_outline
                      : Icons.remove_circle_outline,
                  size: 18,
                  color: _movements[index].quantityDelta >= 0
                      ? AppColors.success
                      : AppColors.danger,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _movementLabel(_movements[index].type),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  '${_movements[index].quantityDelta >= 0 ? '+' : ''}'
                  '${_quantity(_movements[index].quantityDelta)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ],
            ),
            if (index != _movements.length - 1)
              const Divider(height: 18, color: AppColors.border),
          ],
        ],
      ),
    );
  }
}

String _movementLabel(StockMovementType type) => switch (type) {
  StockMovementType.purchasePost => 'Purchase posted',
  StockMovementType.purchaseVoid => 'Purchase voided',
  StockMovementType.purchaseReturn => 'Purchase return',
  StockMovementType.sale => 'Sale',
  StockMovementType.saleVoid => 'Sale voided',
  StockMovementType.adjustmentGain => 'Stock count gain',
  StockMovementType.adjustmentLoss => 'Stock count loss',
  StockMovementType.openingStock => 'Opening stock',
};

String _quantity(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);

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
