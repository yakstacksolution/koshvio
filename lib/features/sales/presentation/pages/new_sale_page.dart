import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../injection_container.dart';
import '../../../inventory/domain/entities/category_entity.dart';
import '../../../inventory/domain/entities/product_entity.dart';
import '../../../inventory/domain/repositories/category_repository.dart';
import '../../../../core/pagination/paginated.dart';
import '../../../inventory/domain/repositories/product_repository.dart';
import '../../../inventory/presentation/inventory_context.dart';
import '../../domain/entities/sale_entity.dart';
import '../bloc/sales_bloc.dart';
import 'sale_checkout_page.dart';

class NewSalePage extends StatefulWidget {
  const NewSalePage({super.key, this.initialProduct});

  /// Preselects a product when the sale starts from Product Details. The sale
  /// still goes through the normal review/checkout flow so a complete sale
  /// record and its stock movement are created together.
  final ProductEntity? initialProduct;

  @override
  State<NewSalePage> createState() => _NewSalePageState();
}

class _NewSalePageState extends State<NewSalePage> {
  final _search = TextEditingController();
  final Map<String, SaleLineInput> _cart = {};
  List<ProductEntity> _products = const [];
  List<CategoryEntity> _categories = const [];
  String? _categoryId;
  bool _loading = true;
  String? _error;
  late InventoryContext _inventoryContext;

  @override
  void initState() {
    super.initState();
    _inventoryContext = InventoryContext.of(context);
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!_inventoryContext.isValid) {
      setState(() {
        _loading = false;
        _error = 'Create or select a shop first';
      });
      return;
    }

    // The sale picker needs the full catalogue for local search/selection.
    final productsResult = await sl<ProductRepository>().getProducts(
      ProductFilter(shopId: _inventoryContext.shopId),
      page: const PageQuery(limit: 100000),
    );
    final categoriesResult = await sl<CategoryRepository>().getCategories(
      _inventoryContext.shopId,
    );
    if (!mounted) return;

    String? error;
    var products = <ProductEntity>[];
    var categories = <CategoryEntity>[];
    productsResult.fold(
      (failure) => error = failure.message,
      (value) => products = value.items,
    );
    categoriesResult.fold(
      (failure) => error ??= failure.message,
      (value) => categories = value,
    );
    setState(() {
      _products = products;
      _categories = categories;
      _error = error;
      _loading = false;
    });

    final initialProduct = widget.initialProduct;
    if (initialProduct != null &&
        products.any((item) => item.id == initialProduct.id) &&
        !_cart.containsKey(initialProduct.id)) {
      final currentProduct = products.firstWhere(
        (item) => item.id == initialProduct.id,
      );
      _add(currentProduct);
    }
  }

  List<ProductEntity> get _visibleProducts {
    final query = _search.text.trim().toLowerCase();
    return _products.where((product) {
      if (!product.isActive || product.currentStock <= 0) return false;
      if (_categoryId != null && product.categoryId != _categoryId) {
        return false;
      }
      return query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.sku.toLowerCase().contains(query) ||
          (product.barcode?.toLowerCase().contains(query) ?? false);
    }).toList();
  }

  String? _categoryName(String? categoryId) {
    if (categoryId == null) return null;
    for (final category in _categories) {
      if (category.id == categoryId) return category.name;
    }
    return null;
  }

  void _add(ProductEntity product) {
    final current = _cart[product.id];
    final nextQuantity = (current?.quantity ?? 0) + 1;
    if (nextQuantity > product.currentStock) {
      AppUtils.showSnackBar(
        context,
        MsgType.info,
        'Only ${_quantity(product.currentStock)} units are available',
      );
      return;
    }
    setState(() {
      _cart[product.id] =
          current?.copyWith(quantity: nextQuantity) ??
          SaleLineInput(
            productId: product.id,
            productName: product.name,
            sku: product.sku,
            categoryId: product.categoryId,
            categoryName: _categoryName(product.categoryId),
            quantity: 1,
            unitSellingPrice: product.sellingPrice,
            estimatedUnitCost: product.purchasePrice,
            availableStock: product.currentStock,
          );
    });
  }

  Future<void> _reviewSale() async {
    if (_cart.isEmpty) return;
    final bloc = context.read<SalesBloc>();
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: SaleCheckoutPage(
            contextData: _inventoryContext,
            initialItems: _cart.values.toList(),
          ),
        ),
      ),
    );
    if (saved == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('New Sale'),
        backgroundColor: AppColors.background,
      ),
      bottomNavigationBar: _cart.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton(
                  onPressed: _reviewSale,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(54),
                    backgroundColor: AppColors.primary,
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.shopping_bag_outlined),
                      const SizedBox(width: 8),
                      Text('${_cart.length} in cart'),
                      const Spacer(),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('TOTAL', style: TextStyle(fontSize: 9)),
                          Text(
                            _cart.values
                                .fold<double>(
                                  0,
                                  (sum, item) =>
                                      sum +
                                      item.quantity * item.unitSellingPrice,
                                )
                                .toStringAsFixed(2),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
            ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: _load, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final products = _visibleProducts;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search products, SKU, or barcode',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              fillColor: AppColors.card,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
        ),
        SizedBox(
          height: 42,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _categoryId == null,
                onSelected: (_) => setState(() => _categoryId = null),
              ),
              const SizedBox(width: 8),
              for (final category in _categories.where(
                (item) => item.active,
              )) ...[
                ChoiceChip(
                  label: Text(category.name),
                  selected: _categoryId == category.id,
                  onSelected: (_) => setState(() => _categoryId = category.id),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: products.isEmpty
              ? const Center(child: Text('No sellable products found'))
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
                  itemCount: products.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, index) {
                    final product = products[index];
                    final cartItem = _cart[product.id];
                    return _ProductSaleCard(
                      product: product,
                      cartQuantity: cartItem?.quantity ?? 0,
                      onAdd: () => _add(product),
                      onRemove: cartItem == null
                          ? null
                          : () => setState(() {
                              if (cartItem.quantity <= 1) {
                                _cart.remove(product.id);
                              } else {
                                _cart[product.id] = cartItem.copyWith(
                                  quantity: cartItem.quantity - 1,
                                );
                              }
                            }),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ProductSaleCard extends StatelessWidget {
  const _ProductSaleCard({
    required this.product,
    required this.cartQuantity,
    required this.onAdd,
    required this.onRemove,
  });

  final ProductEntity product;
  final double cartQuantity;
  final VoidCallback onAdd;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        onTap: onAdd,
        borderRadius: BorderRadius.circular(13),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: cartQuantity > 0
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : AppColors.border,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 62,
                height: 62,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: product.imageUrl?.isNotEmpty ?? false
                    ? Image.network(
                        product.imageUrl!,
                        fit: BoxFit.cover,
                        cacheWidth: 200,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.inventory_2_outlined,
                          size: 28,
                          color: AppColors.primaryDark,
                        ),
                      )
                    : const Icon(
                        Icons.inventory_2_outlined,
                        size: 28,
                        color: AppColors.primaryDark,
                      ),
              ),
              const SizedBox(width: 11),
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
                      'SKU ${product.sku}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${_quantity(product.currentStock)} available',
                        style: textTheme.bodyTextSmall?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    product.sellingPrice.toStringAsFixed(2),
                    style: textTheme.bodyTextLarge?.copyWith(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Container(
                    height: 30,
                    decoration: BoxDecoration(
                      color: cartQuantity > 0
                          ? AppColors.primaryLight
                          : AppColors.primary,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: cartQuantity <= 0
                        ? const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Icon(
                              Icons.add_rounded,
                              size: 20,
                              color: Colors.white,
                            ),
                          )
                        : Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InkWell(
                                onTap: onRemove,
                                borderRadius: BorderRadius.circular(15),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 7),
                                  child: Icon(
                                    Icons.remove_rounded,
                                    size: 18,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                              Text(
                                _quantity(cartQuantity),
                                style: textTheme.bodyTextSmall?.copyWith(
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              InkWell(
                                onTap: onAdd,
                                borderRadius: BorderRadius.circular(15),
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 7),
                                  child: Icon(
                                    Icons.add_rounded,
                                    size: 18,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ],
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

String _quantity(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}
