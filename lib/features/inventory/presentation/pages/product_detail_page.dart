import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../injection_container.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/product_entity.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../bloc/product/product_bloc.dart';
import '../bloc/product/product_event.dart';
import '../bloc/product/product_state.dart';
import '../widgets/stock_action_sheet.dart';
import '../widgets/stock_status_badge.dart';
import 'add_edit_product_page.dart';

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
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasImage = product.imageUrl != null && product.imageUrl!.isNotEmpty;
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
          AppUtils.showSnackBar(context, MsgType.success, 'Product archived');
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
              Center(
                child: Container(
                  width: 120,
                  height: 120,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: hasImage
                      ? Image.network(
                          product.imageUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 720,
                        )
                      : const Icon(
                          Icons.inventory_2_outlined,
                          size: 44,
                          color: AppColors.primaryDark,
                        ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  product.name,
                  style: textTheme.headingSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Center(child: StockStatusBadge(status: product.stockStatus)),
              const SizedBox(height: 20),
              _InfoCard(
                rows: [
                  ('Current stock', product.currentStock.toStringAsFixed(0)),
                  ('Min stock level', product.minStockLevel.toStringAsFixed(0)),
                  ('SKU', product.sku),
                  if (product.barcode != null) ('Barcode', product.barcode!),
                  if (product.brand != null) ('Brand', product.brand!),
                  ('Average cost', product.purchasePrice.toStringAsFixed(2)),
                  ('Selling price', product.sellingPrice.toStringAsFixed(2)),
                  ('Stock value', product.stockValue.toStringAsFixed(2)),
                  ('Taxable', product.taxable ? 'Yes' : 'No'),
                  ('Tracks batches', product.tracksBatches ? 'Yes' : 'No'),
                  ('Status', product.isActive ? 'Active' : 'Inactive'),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: canStockIn
                          ? () => _recordStockAction(
                              context,
                              StockActionType.restock,
                            )
                          : null,
                      icon: const Icon(Icons.add_box_outlined),
                      label: const Text('Restock'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: product.currentStock <= 0 || !canStockOut
                          ? null
                          : () => _recordStockAction(
                              context,
                              StockActionType.sale,
                            ),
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
              const SizedBox(height: 12),
              if (canManageProducts)
                OutlinedButton.icon(
                  onPressed: () => _confirmArchive(context),
                  icon: const Icon(
                    Icons.archive_outlined,
                    color: AppColors.danger,
                  ),
                  label: const Text(
                    'Archive product',
                    style: TextStyle(color: AppColors.danger),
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

  Future<void> _recordStockAction(
    BuildContext context,
    StockActionType type,
  ) async {
    final changed = await showStockActionSheet(
      context: context,
      product: product,
      type: type,
    );
    if (!changed || !context.mounted) return;

    sl<InventoryRefreshCubit>().productsChanged(product.shopId);
    AppUtils.showSnackBar(
      context,
      MsgType.success,
      type == StockActionType.restock
          ? 'Stock added successfully'
          : 'Sale recorded successfully',
    );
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
}

class _InfoCard extends StatelessWidget {
  const _InfoCard({required this.rows});

  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          for (int i = 0; i < rows.length; i++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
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
