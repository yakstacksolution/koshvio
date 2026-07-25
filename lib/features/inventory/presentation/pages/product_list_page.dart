import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/entities/category_entity.dart';
import '../../domain/repositories/category_repository.dart';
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
  List<CategoryEntity> _categories = const [];
  String _sort = 'newest';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadCategories());
  }

  Future<void> _loadCategories() async {
    final shopId = InventoryContext.of(context).shopId;
    final result = await sl<CategoryRepository>().getCategories(shopId);
    if (!mounted) return;
    result.fold(
      (_) {},
      (categories) => setState(() => _categories = categories),
    );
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
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sort products',
            initialValue: _sort,
            onSelected: (value) => setState(() => _sort = value),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'newest', child: Text('Newest first')),
              PopupMenuItem(value: 'name', child: Text('Name A–Z')),
              PopupMenuItem(value: 'stock_low', child: Text('Lowest stock')),
              PopupMenuItem(value: 'value_high', child: Text('Highest value')),
            ],
            icon: const Icon(Icons.sort_rounded),
          ),
        ],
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
                  final products = List<ProductEntity>.of(state.products);
                  switch (_sort) {
                    case 'name':
                      products.sort(
                        (a, b) => a.name.toLowerCase().compareTo(
                          b.name.toLowerCase(),
                        ),
                      );
                    case 'stock_low':
                      products.sort(
                        (a, b) => a.currentStock.compareTo(b.currentStock),
                      );
                    case 'value_high':
                      products.sort(
                        (a, b) => b.stockValue.compareTo(a.stockValue),
                      );
                  }
                  final isLoading =
                      state.status == ProductStatus.loading &&
                      products.isEmpty;
                  final showLoader = !state.hasReachedMax;

                  // The toolbar (search + filters) stays mounted at all times so
                  // an empty result never hides the controls — only the list
                  // area below swaps to a spinner or an empty message.
                  final Widget listArea;
                  if (isLoading) {
                    listArea = const Center(
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    );
                  } else if (products.isEmpty) {
                    listArea = const _EmptyProducts();
                  } else {
                    listArea = ListView.separated(
                      controller: _scrollController,
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                      itemCount: products.length + (showLoader ? 1 : 0),
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (_, i) {
                        if (i >= products.length) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 20),
                            child: Center(
                              child: SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                ),
                              ),
                            ),
                          );
                        }
                        return _ProductRow(
                          product: products[i],
                          onTap: () => _openDetail(context, products[i]),
                        );
                      },
                    );
                  }

                  return Column(
                    children: [
                      _ProductsToolbar(
                        products: state.products,
                        categories: _categories,
                      ),
                      Expanded(child: listArea),
                    ],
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

class _ProductsToolbar extends StatelessWidget {
  const _ProductsToolbar({required this.products, required this.categories});

  final List<ProductEntity> products;
  final List<CategoryEntity> categories;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final totalValue = products.fold<double>(
      0,
      (total, product) => total + product.stockValue,
    );
    final activeCategories = categories.where((c) => c.active).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            onChanged: (v) =>
                context.read<ProductBloc>().add(SearchProductsChanged(v)),
            decoration: InputDecoration(
              hintText: 'Search products',
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              isDense: true,
              filled: true,
              fillColor: AppColors.card,
              contentPadding: const EdgeInsets.symmetric(vertical: 13),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 12),
          const _StockFilterBar(),
          if (activeCategories.isNotEmpty) ...[
            const SizedBox(height: 8),
            _CategoryFilterBar(categories: activeCategories),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Text(
                '${products.length} '
                '${products.length == 1 ? 'product' : 'products'}',
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const Spacer(),
              Text(
                'Stock value  ',
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              Text(
                formatCurrency(totalValue),
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryFilterBar extends StatelessWidget {
  const _CategoryFilterBar({required this.categories});

  final List<CategoryEntity> categories;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductBloc, ProductState>(
      buildWhen: (a, b) =>
          a.filter?.categoryId != b.filter?.categoryId ||
          a.filter?.archivedOnly != b.filter?.archivedOnly,
      builder: (context, state) {
        final selectedId = state.filter?.categoryId;
        final archivedOnly = state.filter?.archivedOnly ?? false;
        final bloc = context.read<ProductBloc>();

        return Row(
          children: [
            Expanded(
              child: _CategoryDropdown(
                categories: categories,
                selectedId: selectedId,
                onSelected: (value) =>
                    bloc.add(ProductCategoryFilterChanged(value)),
              ),
            ),
            const SizedBox(width: 8),
            _CompactFilterButton(
              label: 'Archived',
              selected: archivedOnly,
              onTap: () =>
                  bloc.add(ProductArchivedFilterChanged(!archivedOnly)),
            ),
          ],
        );
      },
    );
  }
}

class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({
    required this.categories,
    required this.selectedId,
    required this.onSelected,
  });

  final List<CategoryEntity> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    // Resolve the label with a plain loop — firstWhere's `orElse` return type is
    // checked against the list's reified element type (CategoryModel), which a
    // CategoryEntity closure violates.
    var selectedName = 'All categories';
    if (selectedId != null) {
      for (final category in categories) {
        if (category.id == selectedId) {
          selectedName = category.name;
          break;
        }
      }
    }

    // PopupMenuButton never fires onSelected for a null value (it treats null as
    // "dismissed"), so "All categories" uses a non-null sentinel that we map
    // back to null when dispatching.
    const allValue = '__all__';
    return PopupMenuButton<String>(
      onSelected: (value) => onSelected(value == allValue ? null : value),
      initialValue: selectedId ?? allValue,
      position: PopupMenuPosition.under,
      constraints: const BoxConstraints(minWidth: 220),
      itemBuilder: (_) => [
        const PopupMenuItem<String>(
          value: allValue,
          child: Text('All categories'),
        ),
        for (final category in categories)
          PopupMenuItem<String>(
            value: category.id,
            child: Text(category.name),
          ),
      ],
      child: Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.category_outlined,
              size: 16,
              color: AppColors.textSecondary,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                selectedName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyTextSmall?.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const Icon(
              Icons.expand_more_rounded,
              size: 20,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyProducts extends StatelessWidget {
  const _EmptyProducts();

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 40,
              color: AppColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              'No products match',
              style: textTheme.bodyTextMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Try a different filter or search term.',
              textAlign: TextAlign.center,
              style: textTheme.bodyTextSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockFilterBar extends StatelessWidget {
  const _StockFilterBar();

  // (label, filter, flex) — "All" is short so it takes a smaller share of the
  // row, leaving the longer labels enough room to show in full.
  static const _filters = <(String, ProductStockFilter, int)>[
    ('All', ProductStockFilter.all, 2),
    ('In stock', ProductStockFilter.inStock, 3),
    ('Stock low', ProductStockFilter.low, 3),
    ('Out stock', ProductStockFilter.outOfStock, 3),
  ];

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProductBloc, ProductState>(
      buildWhen: (a, b) => a.filter?.stockFilter != b.filter?.stockFilter,
      builder: (context, state) {
        final selected = state.filter?.stockFilter ?? ProductStockFilter.all;
        // Full-width segmented row: each option gets an equal share of the page
        // width via Expanded.
        return SizedBox(
          height: 36,
          child: Row(
            children: [
              for (var index = 0; index < _filters.length; index++) ...[
                if (index != 0) const SizedBox(width: 6),
                Expanded(
                  flex: _filters[index].$3,
                  child: _CompactFilterButton(
                    label: _filters[index].$1,
                    selected: _filters[index].$2 == selected,
                    onTap: () => context.read<ProductBloc>().add(
                      ProductStockFilterChanged(_filters[index].$2),
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CompactFilterButton extends StatelessWidget {
  const _CompactFilterButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          height: 32,
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.background,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.product, required this.onTap});

  final ProductEntity product;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasImage =
        product.imageUrl != null && product.imageUrl!.trim().isNotEmpty;
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          padding: const EdgeInsets.all(12),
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
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.inventory_2_outlined,
                          color: AppColors.primaryDark,
                          size: 20,
                        ),
                      )
                    : const Icon(
                        Icons.inventory_2_outlined,
                        color: AppColors.primaryDark,
                        size: 20,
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
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${formatCurrency(product.sellingPrice)}  ·  SKU ${product.sku}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: _quantity(product.currentStock),
                          style: textTheme.bodyTextMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        TextSpan(
                          text: ' in stock',
                          style: textTheme.bodyMiniSubTitle?.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 5),
                  StockStatusBadge(status: product.stockStatus),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _quantity(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
