import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../injection_container.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/product_entity.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../bloc/product/product_bloc.dart';
import '../bloc/product/product_event.dart';
import '../bloc/product/product_state.dart';
import '../inventory_context.dart';
import '../widgets/stock_status_badge.dart';
import 'add_edit_product_page.dart';
import 'product_detail_page.dart';

class ProductListPage extends StatelessWidget {
  const ProductListPage({super.key, this.initialStockFilter});

  final ProductStockFilter? initialStockFilter;

  @override
  Widget build(BuildContext context) {
    final ctx = InventoryContext.of(context);
    return BlocProvider(
      create: (_) => sl<ProductBloc>()
        ..add(
          LoadProductsRequested(
            ProductFilter(
              shopId: ctx.shopId,
              stockFilter: initialStockFilter ?? ProductStockFilter.all,
            ),
          ),
        ),
      child: const _ProductListView(),
    );
  }
}

class _ProductListView extends StatefulWidget {
  const _ProductListView();

  @override
  State<_ProductListView> createState() => _ProductListViewState();
}

class _ProductListViewState extends State<_ProductListView> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      context.read<ProductBloc>().add(const LoadMoreProductsRequested());
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeShop = context.watch<ShopBloc>().state.activeShop;
    final canManageProducts =
        activeShop?.can(MemberPermission.manageProducts) ?? true;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Products'),
        elevation: 0,
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.textPrimary,
      ),
      floatingActionButton: canManageProducts
          ? FloatingActionButton.extended(
              onPressed: () => _openAdd(context),
              backgroundColor: AppColors.primary,
              icon: const Icon(Icons.add),
              label: const Text('Add product'),
            )
          : null,
      body: BlocListener<InventoryRefreshCubit, InventoryRefreshState>(
        bloc: sl<InventoryRefreshCubit>(),
        listener: (context, refresh) {
          final bloc = context.read<ProductBloc>();
          final filter = bloc.state.filter;
          if (filter != null && filter.shopId == refresh.shopId) {
            bloc.add(LoadProductsRequested(filter));
          }
        },
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: TextField(
                onChanged: (v) =>
                    context.read<ProductBloc>().add(SearchProductsChanged(v)),
                decoration: InputDecoration(
                  hintText: 'Search by name, SKU or barcode',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: AppColors.card,
                  contentPadding: const EdgeInsets.symmetric(vertical: 4),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border),
                  ),
                ),
              ),
            ),
            _StockFilterBar(),
            Expanded(
              child: BlocConsumer<ProductBloc, ProductState>(
                listener: (context, state) {
                  if (state.status == ProductStatus.failure) {
                    AppUtils.showSnackBar(
                      context,
                      MsgType.error,
                      state.errorMessage ?? 'Error',
                    );
                  }
                },
                builder: (context, state) {
                  if (state.status == ProductStatus.loading &&
                      state.products.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (state.products.isEmpty) {
                    return Center(
                      child: Text(
                        'No products found.',
                        style: KoshvioTheme.getTextTheme(context).bodyTextMedium
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    );
                  }
                  final showLoader = !state.hasReachedMax;
                  return ListView.separated(
                    controller: _scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                    itemCount: state.products.length + (showLoader ? 1 : 0),
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      if (i >= state.products.length) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Center(
                            child: SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.4),
                            ),
                          ),
                        );
                      }
                      return _ProductCard(
                        product: state.products[i],
                        onTap: () => _openDetail(context, state.products[i]),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openAdd(BuildContext context) async {
    await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const AddEditProductPage()));
  }

  Future<void> _openDetail(BuildContext context, ProductEntity product) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ProductDetailPage(product: product)),
    );
  }
}

class _StockFilterBar extends StatelessWidget {
  static const _filters = <(String, ProductStockFilter)>[
    ('All', ProductStockFilter.all),
    ('In stock', ProductStockFilter.inStock),
    ('Low', ProductStockFilter.low),
    ('Out', ProductStockFilter.outOfStock),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductBloc, ProductState>(
      buildWhen: (a, b) => a.filter?.stockFilter != b.filter?.stockFilter,
      builder: (context, state) {
        final selected = state.filter?.stockFilter ?? ProductStockFilter.all;
        return SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: _filters.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (_, i) {
              final (label, value) = _filters[i];
              final isSel = value == selected;
              return ChoiceChip(
                label: Text(label),
                selected: isSel,
                onSelected: (_) => context.read<ProductBloc>().add(
                  ProductStockFilterChanged(value),
                ),
                selectedColor: AppColors.primary,
                backgroundColor: AppColors.card,
                labelStyle: TextStyle(
                  color: isSel ? Colors.white : AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: AppColors.border),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onTap});

  final ProductEntity product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasImage = product.imageUrl != null && product.imageUrl!.isNotEmpty;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: hasImage
                    ? Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        cacheWidth: 150,
                      )
                    : const Icon(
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'SKU: ${product.sku}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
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
                  StockStatusBadge(status: product.stockStatus),
                  const SizedBox(height: 4),
                  Text(
                    '${product.currentStock.toStringAsFixed(0)} left',
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: AppColors.textSecondary,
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
