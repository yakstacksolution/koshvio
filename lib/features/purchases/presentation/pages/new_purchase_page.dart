import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/pagination/paginated.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../../inventory/domain/entities/category_entity.dart';
import '../../../inventory/domain/entities/product_entity.dart';
import '../../../inventory/domain/repositories/category_repository.dart';
import '../../../inventory/domain/repositories/product_repository.dart';
import '../../../inventory/presentation/inventory_context.dart';
import '../../../inventory/presentation/pages/add_edit_product_page.dart';
import '../../domain/entities/purchase_entity.dart';
import '../../domain/repositories/purchase_repository.dart';
import '../widgets/supplier_fields.dart';

/// Records a purchase / stock-in. Works offline: it reads the catalogue from
/// the Firestore cache and the write itself is queued by the repository.
class NewPurchasePage extends StatefulWidget {
  const NewPurchasePage({super.key, this.initialProduct, this.initialPurchase});

  /// When set, this product is pre-added to the purchase (used by the
  /// per-product "Restock" shortcut so all stock-in flows through purchases).
  final ProductEntity? initialProduct;
  final PurchaseEntity? initialPurchase;

  @override
  State<NewPurchasePage> createState() => _NewPurchasePageState();
}

class _NewPurchasePageState extends State<NewPurchasePage> {
  final _search = TextEditingController();
  final _supplierName = TextEditingController();
  final _supplierPhone = TextEditingController();
  final _note = TextEditingController();
  final _paid = TextEditingController();

  final Map<String, PurchaseLineInput> _cart = {};
  List<ProductEntity> _products = const [];
  List<CategoryEntity> _categories = const [];
  List<SupplierOption> _suppliers = const [];
  String _paymentMethod = 'cash';
  String _paymentChoice = 'paid';
  bool _loading = true;
  bool _saving = false;
  bool _draftSaving = false;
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
    _supplierName.dispose();
    _supplierPhone.dispose();
    _note.dispose();
    _paid.dispose();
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
    final productsResult = await sl<ProductRepository>().getProducts(
      ProductFilter(shopId: _inventoryContext.shopId),
      page: const PageQuery(limit: 100000),
    );
    final categoriesResult = await sl<CategoryRepository>().getCategories(
      _inventoryContext.shopId,
    );
    final purchasesResult = await sl<PurchaseRepository>().getPurchases(
      _inventoryContext.shopId,
      page: const PageQuery(limit: 100000),
    );
    if (!mounted) return;

    String? error;
    var products = <ProductEntity>[];
    var categories = <CategoryEntity>[];
    final suppliers = <String, SupplierOption>{};
    void addSupplier(String? name, String? phone) {
      final cleanName = name?.trim() ?? '';
      if (cleanName.isEmpty) return;
      final cleanPhone = phone?.trim();
      final key = '${cleanName.toLowerCase()}|${cleanPhone ?? ''}';
      suppliers[key] = SupplierOption(
        name: cleanName,
        phone: cleanPhone == null || cleanPhone.isEmpty ? null : cleanPhone,
      );
    }

    productsResult.fold(
      (failure) => error = failure.message,
      (value) => products = value.items,
    );
    for (final product in products) {
      addSupplier(product.supplierName, product.supplierPhone);
    }
    categoriesResult.fold(
      (failure) => error ??= failure.message,
      (value) => categories = value,
    );
    purchasesResult.fold((_) {}, (value) {
      for (final purchase in value.items) {
        addSupplier(purchase.supplierName, purchase.supplierPhone);
      }
    });
    final supplierOptions = suppliers.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    setState(() {
      _products = products;
      _categories = categories;
      _suppliers = supplierOptions;
      _error = error;
      _loading = false;
    });

    // Pre-add the product the user tapped "Restock" on.
    final initial = widget.initialProduct;
    if (initial != null && !_cart.containsKey(initial.id)) {
      _addProduct(initial);
    }
    final draft = widget.initialPurchase;
    if (draft != null && draft.status == 'draft' && _cart.isEmpty) {
      for (final item in draft.items) {
        final matches = products.where(
          (product) => product.id == item.productId,
        );
        if (matches.isEmpty) continue;
        final product = matches.first;
        _cart[product.id] = PurchaseLineInput(
          productId: product.id,
          productName: product.name,
          sku: product.sku,
          categoryId: product.categoryId,
          categoryName: item.categoryName,
          quantity: item.quantity,
          unitCost: item.unitCost,
          currentStock: product.currentStock,
          averageCost: product.purchasePrice,
        );
      }
      _supplierName.text = draft.supplierName ?? '';
      _supplierPhone.text = draft.supplierPhone ?? '';
      _note.text = draft.note ?? '';
      _paymentMethod = draft.paymentMethod;
      if (mounted) setState(() {});
    }
  }

  List<ProductEntity> get _visibleProducts {
    final query = _search.text.trim().toLowerCase();
    return _products.where((product) {
      if (!product.isActive) return false;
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

  double get _subtotal =>
      _cart.values.fold(0, (total, line) => total + line.lineTotal);

  void _addProduct(ProductEntity product) {
    setState(() {
      final current = _cart[product.id];
      _cart[product.id] =
          current?.copyWith(quantity: current.quantity + 1) ??
          PurchaseLineInput(
            productId: product.id,
            productName: product.name,
            sku: product.sku,
            categoryId: product.categoryId,
            categoryName: _categoryName(product.categoryId),
            quantity: 1,
            unitCost: 0,
            currentStock: product.currentStock,
            averageCost: product.purchasePrice,
          );
    });
  }

  void _updateLine(String id, {double? quantity, double? unitCost}) {
    final line = _cart[id];
    if (line == null) return;
    setState(() {
      if (quantity != null && quantity <= 0) {
        _cart.remove(id);
      } else {
        _cart[id] = line.copyWith(quantity: quantity, unitCost: unitCost);
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_cart.isEmpty) {
      AppUtils.showSnackBar(context, MsgType.info, 'Add at least one product');
      return;
    }
    if (!_inventoryContext.isValid) return;

    final paid = switch (_paymentChoice) {
      'paid' => _subtotal,
      'credit' || 'unpaid' => 0.0,
      _ => double.tryParse(_paid.text.trim()) ?? 0.0,
    };
    if (_cart.values.any((line) => line.quantity <= 0 || line.unitCost <= 0)) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Every item needs a quantity and purchase cost above zero',
      );
      return;
    }
    if (paid < 0 || paid > _subtotal) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Paid amount must be between 0 and the purchase total',
      );
      return;
    }
    if (_paymentChoice == 'partial' && (paid <= 0 || paid >= _subtotal)) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Partial payment must be more than zero and less than the total',
      );
      return;
    }
    if (paid < _subtotal && _supplierName.text.trim().isEmpty) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Add a supplier name when recording an amount due',
      );
      return;
    }

    setState(() => _saving = true);
    final result = await sl<PurchaseRepository>().createPurchase(
      CreatePurchaseRequest(
        businessId: _inventoryContext.businessId,
        shopId: _inventoryContext.shopId,
        items: _cart.values.toList(),
        paidAmount: paid,
        paymentMethod: _paymentMethod,
        supplierName: _supplierName.text,
        supplierPhone: _supplierPhone.text,
        note: _note.text,
        purchaseId: widget.initialPurchase?.id,
        idempotencyKey:
            widget.initialPurchase?.id ??
            'purchase_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      (failure) =>
          AppUtils.showSnackBar(context, MsgType.error, failure.message),
      (purchase) {
        AppUtils.showSnackBar(context, MsgType.success, 'Purchase recorded');
        Navigator.of(context).pop(purchase);
      },
    );
  }

  Future<void> _saveDraft() async {
    if (_draftSaving || _cart.isEmpty) {
      if (_cart.isEmpty) {
        AppUtils.showSnackBar(
          context,
          MsgType.info,
          'Add at least one product before saving a draft',
        );
      }
      return;
    }
    setState(() => _draftSaving = true);
    final result = await sl<PurchaseRepository>().saveDraft(
      CreatePurchaseRequest(
        businessId: _inventoryContext.businessId,
        shopId: _inventoryContext.shopId,
        items: _cart.values.toList(),
        paidAmount: 0,
        paymentMethod: _paymentMethod,
        supplierName: _supplierName.text,
        supplierPhone: _supplierPhone.text,
        note: _note.text,
        purchaseId: widget.initialPurchase?.id,
        idempotencyKey:
            widget.initialPurchase?.id ??
            'draft_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    if (!mounted) return;
    setState(() => _draftSaving = false);
    result.fold(
      (failure) =>
          AppUtils.showSnackBar(context, MsgType.error, failure.message),
      (draft) {
        AppUtils.showSnackBar(context, MsgType.success, 'Draft saved');
        Navigator.of(context).pop(draft);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        centerTitle: false,
        title: Text(
          widget.initialPurchase == null ? 'Record Purchase' : 'Edit Draft',
          style: TextStyle(fontSize: 16),
        ),
        backgroundColor: AppColors.background,
        actions: [
          TextButton.icon(
            onPressed: _draftSaving || _saving ? null : _saveDraft,
            icon: _draftSaving
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_outlined, size: 18),
            label: const Text('Save draft'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: _buildBody(),
      bottomNavigationBar: _cart.isEmpty ? null : _buildSummaryBar(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (_error != null && _products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        _PurchaseProgress(hasItems: _cart.isNotEmpty),
        const SizedBox(height: 20),
        Row(
          children: [
            const Expanded(
              child: _SectionHeading(
                title: 'Received items',
                subtitle: 'Enter received quantity and actual unit cost.',
              ),
            ),
            const SizedBox(width: 10),
            OutlinedButton.icon(
              onPressed: _showProductPicker,
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(_cart.isEmpty ? 'Add products' : 'Add more'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_cart.isEmpty)
          _EmptySelectedItems(onAdd: _showProductPicker)
        else
          _buildCart(),
        if (_cart.isNotEmpty) ...[
          const SizedBox(height: 22),
          const _SectionHeading(
            title: 'Purchase details',
            subtitle: 'Supplier, payment, and purchase reference.',
          ),
          const SizedBox(height: 10),
          _buildPurchaseDetails(),
          const SizedBox(height: 16),
          _PurchaseSummary(
            itemCount: _cart.length,
            quantity: _cart.values.fold<double>(
              0,
              (total, line) => total + line.quantity,
            ),
            subtotal: _subtotal,
          ),
        ],
      ],
    );
  }

  Widget _productTile(ProductEntity product, {VoidCallback? onTap}) {
    final inCart = _cart.containsKey(product.id);
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap ?? () => _addProduct(product),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'In stock ${_qty(product.currentStock)} • '
                      'Avg. cost ${formatCurrency(product.purchasePrice)}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                inCart ? Icons.add_circle : Icons.add_circle_outline,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCart() {
    return Column(
      children: [
        for (var index = 0; index < _cart.values.length; index++) ...[
          _cartLine(_cart.values.elementAt(index)),
          if (index != _cart.values.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _cartLine(PurchaseLineInput line) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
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
                      line.productName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${line.sku} • ${_qty(line.currentStock)} currently in stock',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove item',
                visualDensity: VisualDensity.compact,
                onPressed: () => _updateLine(line.productId, quantity: 0),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                  size: 20,
                ),
              ),
            ],
          ),
          const Divider(height: 22, color: AppColors.border),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'QUANTITY RECEIVED',
                      style: TextStyle(
                        fontSize: 9,
                        letterSpacing: 0.5,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    _Stepper(
                      quantity: line.quantity,
                      onChanged: (q) =>
                          _updateLine(line.productId, quantity: q),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 112,
                child: TextFormField(
                  key: ValueKey('${line.productId}-cost'),
                  initialValue: _qty(line.unitCost),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  textAlign: TextAlign.end,
                  decoration: const InputDecoration(
                    isDense: true,
                    labelText: 'Unit cost',
                    prefixText: 'Rs. ',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (value) => _updateLine(
                    line.productId,
                    unitCost: double.tryParse(value) ?? line.unitCost,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text(
                'Line total',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const Spacer(),
              Text(
                formatCurrency(line.lineTotal),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showProductPicker() async {
    _search.clear();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) {
          final products = _visibleProducts;
          return Container(
            height: MediaQuery.sizeOf(context).height * 0.82,
            decoration: const BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Container(
                    width: 52,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Add products',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'Select products included in this delivery.',
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: TextField(
                      controller: _search,
                      autofocus: false,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Search name, SKU, or barcode',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _search.text.isEmpty
                            ? null
                            : IconButton(
                                onPressed: () {
                                  _search.clear();
                                  setSheetState(() {});
                                },
                                icon: const Icon(Icons.close_rounded, size: 18),
                              ),
                        filled: true,
                        fillColor: AppColors.card,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(color: AppColors.border),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: products.isEmpty
                        ? _EmptyProductSearch(
                            hasQuery: _search.text.trim().isNotEmpty,
                            onCreateProduct: () {
                              Navigator.of(sheetContext).pop();
                              _createProduct();
                            },
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 2, 16, 20),
                            itemCount: products.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, index) {
                              final product = products[index];
                              return _productTile(
                                product,
                                onTap: () {
                                  _addProduct(product);
                                  setSheetState(() {});
                                },
                              );
                            },
                          ),
                  ),
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    decoration: const BoxDecoration(
                      color: AppColors.card,
                      border: Border(top: BorderSide(color: AppColors.border)),
                    ),
                    child: CustomButton(
                      text: _cart.isEmpty
                          ? 'Done'
                          : 'Done • ${_cart.length} selected',
                      icon: Icons.check_rounded,
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      minHeight: 52,
                      borderRadius: 12,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted) setState(() {});
  }

  Widget _buildSummaryBar() {
    return Container(
      height: 120,
      decoration: const BoxDecoration(
        color: AppColors.card,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PURCHASE TOTAL',
                      style: TextStyle(
                        fontSize: 10,
                        letterSpacing: 0.6,
                        color: AppColors.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      formatCurrency(_subtotal),
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 19,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(
                width: 178,
                child: CustomButton(
                  text: 'Record Purchase',
                  icon: Icons.check_circle_outline_rounded,
                  onPressed: _save,
                  isLoading: _saving,
                  minHeight: 52,
                  borderRadius: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _qty(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2);

  Widget _buildPurchaseDetails() {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        dense: true,
        onTap: _editPurchaseDetails,
        leading: const Icon(
          Icons.local_shipping_outlined,
          color: AppColors.primary,
        ),
        title: Text(
          _supplierName.text.trim().isEmpty
              ? 'Supplier & payment'
              : _supplierName.text.trim(),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
        ),
        subtitle: Text(
          '${_paymentChoiceLabel(_paymentChoice)} • '
          '${_paymentLabel(_paymentMethod)} • Tap to edit',
          style: const TextStyle(fontSize: 11),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }

  Future<void> _editPurchaseDetails() async {
    var supplierName = _supplierName.text;
    var supplierPhone = _supplierPhone.text;
    var note = _note.text;
    var method = _paymentMethod;
    var paymentChoice = _paymentChoice == 'credit' ? 'unpaid' : _paymentChoice;
    var paidAmount = _paid.text;
    String? partialError;
    final details = await showModalBottomSheet<_PurchaseDetailsResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.9,
          ),
          decoration: const BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 52,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Row(
                    children: [
                      Icon(
                        Icons.local_shipping_outlined,
                        color: AppColors.primary,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Supplier & payment',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Add who supplied the stock and how the purchase was paid. Supplier is required when an amount remains due.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 20),
                  SupplierFields(
                    suppliers: _suppliers,
                    initialName: supplierName,
                    initialPhone: supplierPhone,
                    onChanged: (value) {
                      supplierName = value.name;
                      supplierPhone = value.phone;
                    },
                  ),
                  const SizedBox(height: 14),
                  CustomDropdown<String>(
                    labelText: 'Payment method',
                    icon: Icons.payments_outlined,
                    value: method,
                    items: const ['cash', 'bank', 'online', 'cheque'],
                    itemLabelBuilder: _paymentLabel,
                    onChanged: (value) {
                      if (value != null) {
                        method = value;
                        setSheetState(() {});
                      }
                    },
                  ),
                  const SizedBox(height: 14),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Payment status',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'paid',
                        label: Text('Paid'),
                        icon: Icon(Icons.check_circle_outline, size: 16),
                      ),
                      ButtonSegment(value: 'partial', label: Text('Partial')),
                      ButtonSegment(value: 'unpaid', label: Text('Due')),
                    ],
                    selected: {paymentChoice},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) {
                      paymentChoice = selection.first;
                      if (paymentChoice != 'partial') partialError = null;
                      setSheetState(() {});
                    },
                  ),
                  if (paymentChoice == 'partial') ...[
                    const SizedBox(height: 14),
                    CustomTextField(
                      key: ValueKey('partial-$paidAmount-$partialError'),
                      initialValue: paidAmount,
                      labelText: 'Amount paid now',
                      hintText: 'Less than ${_subtotal.toStringAsFixed(2)}',
                      icon: Icons.price_check_outlined,
                      errorText: partialError,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      ensureVisibleOnFocus: true,
                      validator: (_) => null,
                      onChanged: (value) {
                        paidAmount = value;
                        if (partialError != null) {
                          setSheetState(() => partialError = null);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 14),
                  CustomTextField(
                    initialValue: note,
                    labelText: 'Reference or note',
                    hintText: 'Invoice number or purchase note',
                    icon: Icons.notes_rounded,
                    maxLines: 3,
                    minLines: 2,
                    isRequired: false,
                    ensureVisibleOnFocus: true,
                    validator: (_) => null,
                    onChanged: (value) => note = value,
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: CustomButton(
                          text: 'Cancel',
                          isOutlined: true,
                          onPressed: () => Navigator.of(sheetContext).pop(),
                          minHeight: 52,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: CustomButton(
                          text: 'Apply Details',
                          icon: Icons.check_rounded,
                          onPressed: () {
                            if (paymentChoice == 'partial') {
                              final paid =
                                  double.tryParse(paidAmount.trim()) ?? 0.0;
                              if (paid <= 0 || paid >= _subtotal) {
                                setSheetState(() {
                                  partialError =
                                      'Enter an amount greater than 0 and less than ${formatCurrency(_subtotal)}';
                                });
                                return;
                              }
                            }
                            Navigator.of(sheetContext).pop(
                              _PurchaseDetailsResult(
                                supplierName: supplierName.trim(),
                                supplierPhone: supplierPhone.trim(),
                                note: note.trim(),
                                paymentMethod: method,
                                paymentChoice: paymentChoice,
                                paidAmount: paidAmount.trim(),
                              ),
                            );
                          },
                          minHeight: 52,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (details != null && mounted) {
      setState(() {
        _supplierName.text = details.supplierName;
        _supplierPhone.text = details.supplierPhone;
        _note.text = details.note;
        _paymentMethod = details.paymentMethod;
        _paymentChoice = details.paymentChoice;
        _paid.text = details.paidAmount;
      });
    }
  }

  String _paymentLabel(String value) {
    switch (value) {
      case 'bank':
        return 'Bank transfer';
      case 'online':
        return 'Online';
      case 'cheque':
        return 'Cheque';
      default:
        return 'Cash';
    }
  }

  String _paymentChoiceLabel(String value) {
    switch (value) {
      case 'partial':
        return 'Partially paid';
      case 'credit':
      case 'unpaid':
        return 'Due';
      default:
        return 'Fully paid';
    }
  }

  Future<void> _createProduct() async {
    final created = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => const AddEditProductPage()));
    if (created == true && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
      await _load();
    }
  }
}

class _PurchaseProgress extends StatelessWidget {
  const _PurchaseProgress({required this.hasItems});

  final bool hasItems;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          _ProgressStep(
            number: '1',
            label: 'Items',
            complete: hasItems,
            active: true,
          ),
          const Expanded(
            child: Divider(indent: 8, endIndent: 8, color: AppColors.border),
          ),
          _ProgressStep(
            number: '2',
            label: 'Details',
            complete: false,
            active: hasItems,
          ),
          const Expanded(
            child: Divider(indent: 8, endIndent: 8, color: AppColors.border),
          ),
          _ProgressStep(
            number: '3',
            label: 'Record',
            complete: false,
            active: false,
          ),
        ],
      ),
    );
  }
}

class _ProgressStep extends StatelessWidget {
  const _ProgressStep({
    required this.number,
    required this.label,
    required this.complete,
    required this.active,
  });

  final String number;
  final String label;
  final bool complete;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final highlighted = complete || active;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 25,
          height: 25,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: highlighted ? AppColors.primary : AppColors.card,
            shape: BoxShape.circle,
            border: Border.all(
              color: highlighted ? AppColors.primary : AppColors.border,
            ),
          ),
          child: complete
              ? const Icon(Icons.check_rounded, size: 15, color: Colors.white)
              : Text(
                  number,
                  style: TextStyle(
                    color: highlighted ? Colors.white : AppColors.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            color: highlighted
                ? AppColors.textPrimary
                : AppColors.textSecondary,
            fontSize: 11,
            fontWeight: highlighted ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
      ],
    );
  }
}

class _EmptySelectedItems extends StatelessWidget {
  const _EmptySelectedItems({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 26),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.inventory_2_outlined,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'No products added',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            'Add the products received from your supplier.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
          const SizedBox(height: 14),
          CustomButton(
            text: 'Add Products',
            icon: Icons.add_rounded,
            onPressed: onAdd,
            widthFactor: 0.45,
            minHeight: 46,
          ),
        ],
      ),
    );
  }
}

class _PurchaseSummary extends StatelessWidget {
  const _PurchaseSummary({
    required this.itemCount,
    required this.quantity,
    required this.subtotal,
  });

  final int itemCount;
  final double quantity;
  final double subtotal;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          _SummaryRow(label: 'Products', value: itemCount.toString()),
          const SizedBox(height: 9),
          _SummaryRow(label: 'Total quantity', value: _displayQty(quantity)),
          const Divider(height: 22, color: AppColors.border),
          _SummaryRow(
            label: 'Purchase total',
            value: formatCurrency(subtotal),
            emphasized: true,
          ),
        ],
      ),
    );
  }

  String _displayQty(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2);
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: TextStyle(
            color: emphasized ? AppColors.textPrimary : AppColors.textSecondary,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: emphasized ? 16 : 13,
            fontWeight: emphasized ? FontWeight.w800 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _PurchaseDetailsResult {
  const _PurchaseDetailsResult({
    required this.supplierName,
    required this.supplierPhone,
    required this.note,
    required this.paymentMethod,
    required this.paymentChoice,
    required this.paidAmount,
  });

  final String supplierName;
  final String supplierPhone;
  final String note;
  final String paymentMethod;
  final String paymentChoice;
  final String paidAmount;
}

class _EmptyProductSearch extends StatelessWidget {
  const _EmptyProductSearch({
    required this.hasQuery,
    required this.onCreateProduct,
  });

  final bool hasQuery;
  final VoidCallback onCreateProduct;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 38,
              color: AppColors.muted,
            ),
            const SizedBox(height: 10),
            Text(
              hasQuery ? 'No matching product' : 'No products available',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            const Text(
              'Products must be created before they can be purchased.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
            if (!hasQuery) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: onCreateProduct,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Create product'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.quantity, required this.onChanged});

  final double quantity;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final canDecrease = quantity > 1;
    final label = quantity == quantity.roundToDouble()
        ? quantity.toInt().toString()
        : quantity.toStringAsFixed(2);
    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Decrease quantity',
            visualDensity: VisualDensity.compact,
            onPressed: canDecrease ? () => onChanged(quantity - 1) : null,
            icon: const Icon(Icons.remove_rounded, size: 18),
          ),
          SizedBox(
            width: 42,
            child: Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
          ),
          IconButton(
            tooltip: 'Increase quantity',
            visualDensity: VisualDensity.compact,
            onPressed: () => onChanged(quantity + 1),
            icon: const Icon(Icons.add_rounded, size: 18),
          ),
        ],
      ),
    );
  }
}
