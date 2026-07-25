import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../injection_container.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../../purchases/domain/entities/purchase_entity.dart';
import '../../../purchases/presentation/pages/new_purchase_page.dart';
import '../../../sales/presentation/bloc/sales_bloc.dart';
import '../../../sales/presentation/pages/new_sale_page.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/product_entity.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../bloc/product/product_bloc.dart';
import '../bloc/product/product_event.dart';
import '../bloc/product/product_state.dart';
import '../widgets/stock_status_badge.dart';
import 'add_edit_product_page.dart';
import 'stock_adjustment_page.dart';
import 'stock_movement_page.dart';

class ProductDetailPage extends StatelessWidget {
  const ProductDetailPage({super.key, required this.product});

  final ProductEntity product;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<ProductBloc>(),
      child: _DetailView(product: product),
    );
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView({required this.product});

  final ProductEntity product;

  @override
  Widget build(BuildContext context) {
    final activeShop = context.watch<ShopBloc>().state.activeShop;
    final canManageProducts =
        activeShop?.can(MemberPermission.manageProducts) ?? true;
    final canStockIn = activeShop?.can(MemberPermission.stockIn) ?? true;
    final canStockOut = activeShop?.can(MemberPermission.stockOut) ?? true;

    return BlocListener<ProductBloc, ProductState>(
      listener: (context, state) {
        if (state.status == ProductStatus.failure) {
          AppUtils.showSnackBar(
            context,
            MsgType.error,
            state.errorMessage ?? 'Error',
          );
        } else if (state.status == ProductStatus.loaded ||
            state.status == ProductStatus.saved) {
          sl<InventoryRefreshCubit>().productsChanged(product.shopId);
          AppUtils.showSnackBar(
            context,
            MsgType.success,
            product.archived ? 'Product restored' : 'Product archived',
          );
          Navigator.of(context).pop(true);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Product Detail'),
          elevation: 0,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
          actions: [
            if (canManageProducts)
              IconButton(
                tooltip: 'Edit',
                icon: const Icon(Icons.edit_outlined),
                onPressed: () async {
                  final changed = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => AddEditProductPage(product: product),
                    ),
                  );
                  if (changed == true && context.mounted) {
                    Navigator.of(context).pop();
                  }
                },
              ),
          ],
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _ProductHeader(product: product),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      label: 'Current stock',
                      value: _qty(product.currentStock),
                      icon: Icons.inventory_2_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetricCard(
                      label: 'Stock value',
                      value: formatCurrency(product.stockValue),
                      icon: Icons.account_balance_wallet_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ActionPanel(
                canStockIn: canStockIn,
                canStockOut: canStockOut,
                canAdjustStock:
                    activeShop?.can(MemberPermission.adjustStock) ?? true,
                isOutOfStock: product.currentStock <= 0,
                onRestock: () => _restock(context),
                onRecordSale: () => _recordSale(context),
                onHistory: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StockMovementPage(product: product),
                  ),
                ),
                onStockCount: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => StockAdjustmentPage(product: product),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _InfoCard(
                title: 'Product identity',
                rows: [
                  ('SKU', product.sku),
                  if (product.barcode != null) ('Barcode', product.barcode!),
                  if (product.brand != null) ('Brand', product.brand!),
                  ('Status', product.isActive ? 'Active' : 'Inactive'),
                ],
              ),
              const SizedBox(height: 14),
              _InfoCard(
                title: 'Stock settings',
                rows: [
                  ('Low stock alert', _qty(product.minStockLevel)),
                  ('Taxable', product.taxable ? 'Yes' : 'No'),
                  ('Batch tracking', product.tracksBatches ? 'Yes' : 'No'),
                ],
              ),
              const SizedBox(height: 14),
              _InfoCard(
                title: 'Pricing',
                rows: [
                  ('Average cost', formatCurrency(product.purchasePrice)),
                  ('Selling price', formatCurrency(product.sellingPrice)),
                ],
              ),
              const SizedBox(height: 14),
              _InfoCard(
                title: 'Preferred supplier',
                rows: [
                  if (product.supplierName != null)
                    ('Supplier', product.supplierName!),
                  if (product.supplierPhone != null)
                    ('Phone', product.supplierPhone!),
                  if (product.supplierName == null &&
                      product.supplierPhone == null)
                    ('Supplier', 'Not set'),
                ],
              ),
              const SizedBox(height: 14),
              if (canManageProducts)
                OutlinedButton.icon(
                  onPressed: () => product.archived
                      ? _confirmRestore(context)
                      : _confirmArchive(context),
                  icon: Icon(
                    product.archived
                        ? Icons.unarchive_outlined
                        : Icons.archive_outlined,
                    color: AppColors.danger,
                  ),
                  label: Text(
                    product.archived ? 'Restore product' : 'Archive product',
                    style: const TextStyle(color: AppColors.danger),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(50),
                    side: const BorderSide(color: AppColors.danger),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Stock-in goes through the single Purchase flow (pre-filled with this
  /// product) so supplier/cost/payment are captured consistently and it shows
  /// up in reports the same way multi-item purchases do.
  Future<void> _restock(BuildContext context) async {
    final created = await Navigator.of(context).push<PurchaseEntity>(
      MaterialPageRoute(
        builder: (_) => NewPurchasePage(initialProduct: product),
      ),
    );
    if (created == null || !context.mounted) return;

    sl<InventoryRefreshCubit>().productsChanged(product.shopId);
    Navigator.of(context).pop(true);
  }

  /// Sales must use the same checkout transaction as the Sales module. This
  /// creates the sale document, line items, payment status, stock movement,
  /// profit/COGS values, and inventory update in one atomic batch.
  Future<void> _recordSale(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider(
          create: (_) =>
              sl<SalesBloc>()..add(LoadSalesRequested(product.shopId)),
          child: NewSalePage(initialProduct: product),
        ),
      ),
    );
    if (saved != true || !context.mounted) return;

    sl<InventoryRefreshCubit>().productsChanged(product.shopId);
    Navigator.of(context).pop(true);
  }

  Future<void> _confirmArchive(BuildContext context) async {
    final bloc = context.read<ProductBloc>();
    await showConfirmActionDialog(
      context,
      title: 'Archive product',
      message:
          'Archived products are hidden from the list but their history is kept. Continue?',
      confirmLabel: 'Archive',
      action: () async => bloc.add(ArchiveProductRequested(product.id)),
    );
  }

  Future<void> _confirmRestore(BuildContext context) async {
    final bloc = context.read<ProductBloc>();
    await showConfirmActionDialog(
      context,
      title: 'Restore product',
      message: 'Restore this product so it can be used in purchases and sales?',
      confirmLabel: 'Restore',
      action: () async => bloc.add(RestoreProductRequested(product.id)),
    );
  }
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 2),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: textTheme.bodyTextMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          for (int i = 0; i < rows.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      rows[i].$1,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    rows[i].$2,
                    textAlign: TextAlign.right,
                    style: textTheme.bodyTextMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            if (i != rows.length - 1)
              const Divider(height: 1, thickness: 0.5, color: AppColors.border),
          ],
        ],
      ),
    );
  }
}

class _ProductHeader extends StatelessWidget {
  const _ProductHeader({required this.product});

  final ProductEntity product;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.headingXSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    StockStatusBadge(status: product.stockStatus),
                    _SmallStatusChip(
                      label: product.isActive ? 'Active' : 'Inactive',
                      color: product.isActive
                          ? AppColors.primaryDark
                          : AppColors.textSecondary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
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
          Icon(icon, color: AppColors.primary, size: 20),
          const SizedBox(height: 12),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.headingXSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPanel extends StatelessWidget {
  const _ActionPanel({
    required this.canStockIn,
    required this.canStockOut,
    required this.canAdjustStock,
    required this.isOutOfStock,
    required this.onRestock,
    required this.onRecordSale,
    required this.onHistory,
    required this.onStockCount,
  });

  final bool canStockIn;
  final bool canStockOut;
  final bool canAdjustStock;
  final bool isOutOfStock;
  final VoidCallback onRestock;
  final VoidCallback onRecordSale;
  final VoidCallback onHistory;
  final VoidCallback onStockCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canStockIn ? onRestock : null,
                icon: const Icon(Icons.add_box_outlined),
                label: const Text('Restock'),
                style: _buttonStyle(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: isOutOfStock || !canStockOut ? null : onRecordSale,
                icon: const Icon(Icons.shopping_cart_checkout_rounded),
                label: const Text('Record sale'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: onHistory,
                icon: const Icon(Icons.history_rounded),
                label: const Text('History'),
                style: _buttonStyle(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: canAdjustStock ? onStockCount : null,
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Stock count'),
                style: _buttonStyle(),
              ),
            ),
          ],
        ),
      ],
    );
  }

  ButtonStyle _buttonStyle() {
    return OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(50),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    );
  }
}

class _SmallStatusChip extends StatelessWidget {
  const _SmallStatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

String _qty(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
