import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/pagination/paginated.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_switch.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../../purchases/domain/repositories/purchase_repository.dart';
import '../../../purchases/presentation/widgets/supplier_fields.dart';
import '../../domain/entities/category_entity.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/entities/unit_entity.dart';
import '../../domain/repositories/product_repository.dart';
import '../bloc/category/category_bloc.dart';
import '../bloc/category/category_event.dart';
import '../bloc/category/category_state.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../bloc/product/product_bloc.dart';
import '../bloc/product/product_event.dart';
import '../bloc/product/product_state.dart';
import '../bloc/unit/unit_bloc.dart';
import '../bloc/unit/unit_event.dart';
import '../bloc/unit/unit_state.dart';
import '../inventory_context.dart';

class AddEditProductPage extends StatelessWidget {
  const AddEditProductPage({super.key, this.product});

  final ProductEntity? product;

  @override
  Widget build(BuildContext context) {
    final ctx = InventoryContext.of(context);
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (_) => sl<UnitBloc>()..add(LoadUnitsRequested(ctx.shopId)),
        ),
        BlocProvider(
          create: (_) =>
              sl<CategoryBloc>()..add(LoadCategoriesRequested(ctx.shopId)),
        ),
        BlocProvider(create: (_) => sl<ProductBloc>()),
      ],
      child: _ProductForm(ctx: ctx, product: product),
    );
  }
}

class _ProductForm extends StatefulWidget {
  const _ProductForm({required this.ctx, this.product});

  final InventoryContext ctx;
  final ProductEntity? product;

  @override
  State<_ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<_ProductForm> {
  final _formKey = GlobalKey<FormState>();

  late final _name = TextEditingController(text: widget.product?.name ?? '');
  late final _sku = TextEditingController(text: widget.product?.sku ?? '');
  late final _barcode = TextEditingController(
    text: widget.product?.barcode ?? '',
  );
  late final _brand = TextEditingController(text: widget.product?.brand ?? '');
  late final _selling = TextEditingController(
    text: widget.product == null
        ? ''
        : widget.product!.sellingPrice.toStringAsFixed(2),
  );
  late final _minStock = TextEditingController(
    text: widget.product == null
        ? ''
        : widget.product!.minStockLevel.toStringAsFixed(0),
  );

  String? _categoryId;
  String? _unitId;
  bool _taxable = false;
  bool _tracksBatches = false;
  bool _active = true;
  String _supplierName = '';
  String _supplierPhone = '';
  List<SupplierOption> _suppliers = const [];
  bool _generatingSku = false;

  bool get _isEditing => widget.product != null;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    if (p != null) {
      _categoryId = p.categoryId;
      _unitId = p.unitId;
      _taxable = p.taxable;
      _tracksBatches = p.tracksBatches;
      _active = p.status == 'active';
      _supplierName = p.supplierName ?? '';
      _supplierPhone = p.supplierPhone ?? '';
    } else {
      // New product: pre-fill an auto-generated SKU on open so the user doesn't
      // have to tap the auto button (they can still edit or regenerate it).
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoSku());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSuppliers());
  }

  @override
  void dispose() {
    for (final c in [_name, _sku, _barcode, _brand, _selling, _minStock]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _autoSku() async {
    setState(() => _generatingSku = true);
    final result = await sl<ProductRepository>().generateSku(
      widget.ctx.shopId,
      '',
    );
    if (!mounted) return;
    result.fold(
      (f) => AppUtils.showSnackBar(context, MsgType.error, f.message),
      (sku) => _sku.text = sku,
    );
    setState(() => _generatingSku = false);
  }

  Future<void> _loadSuppliers() async {
    final options = <String, SupplierOption>{};
    void add(String? name, String? phone) {
      final cleanName = name?.trim() ?? '';
      if (cleanName.isEmpty) return;
      final cleanPhone = phone?.trim();
      final key = '${cleanName.toLowerCase()}|${cleanPhone ?? ''}';
      options[key] = SupplierOption(
        name: cleanName,
        phone: cleanPhone == null || cleanPhone.isEmpty ? null : cleanPhone,
      );
    }

    final productResult = await sl<ProductRepository>().getProducts(
      ProductFilter(shopId: widget.ctx.shopId),
      page: const PageQuery(limit: 100000),
    );
    productResult.fold((_) {}, (page) {
      for (final product in page.items) {
        add(product.supplierName, product.supplierPhone);
      }
    });

    final purchaseResult = await sl<PurchaseRepository>().getPurchases(
      widget.ctx.shopId,
      page: const PageQuery(limit: 100000),
    );
    purchaseResult.fold((_) {}, (page) {
      for (final purchase in page.items) {
        add(purchase.supplierName, purchase.supplierPhone);
      }
    });
    if (!mounted) return;
    final suppliers = options.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    setState(() => _suppliers = suppliers);
  }

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_unitId == null) {
      AppUtils.showSnackBar(context, MsgType.error, 'Please select a unit');
      return;
    }
    final bloc = context.read<ProductBloc>();
    if (_isEditing) {
      bloc.add(
        EditProductRequested(widget.product!.id, {
          'name': _name.text.trim(),
          'barcode': _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
          'category_id': _categoryId,
          'brand': _brand.text.trim().isEmpty ? null : _brand.text.trim(),
          'supplier_name': _supplierName.trim().isEmpty
              ? null
              : _supplierName.trim(),
          'supplier_phone': _supplierPhone.trim().isEmpty
              ? null
              : _supplierPhone.trim(),
          'unit_id': _unitId,
          'selling_price': _num(_selling),
          'min_stock_level': _num(_minStock),
          'taxable': _taxable,
          'tracks_batches': _tracksBatches,
          'status': _active ? 'active' : 'inactive',
        }),
      );
    } else {
      final product = ProductEntity(
        id: '',
        businessId: widget.ctx.businessId,
        shopId: widget.ctx.shopId,
        name: _name.text.trim(),
        sku: _sku.text.trim(),
        barcode: _barcode.text.trim().isEmpty ? null : _barcode.text.trim(),
        categoryId: _categoryId,
        brand: _brand.text.trim().isEmpty ? null : _brand.text.trim(),
        supplierName: _supplierName.trim().isEmpty
            ? null
            : _supplierName.trim(),
        supplierPhone: _supplierPhone.trim().isEmpty
            ? null
            : _supplierPhone.trim(),
        unitId: _unitId!,
        imageUrl: null,
        // Stock and cost are maintained only by purchases. A product is the
        // catalogue definition; creating it must not silently alter inventory.
        purchasePrice: 0,
        sellingPrice: _num(_selling),
        openingStock: 0,
        inventoryValue: 0,
        minStockLevel: _num(_minStock),
        taxable: _taxable,
        tracksBatches: _tracksBatches,
        status: _active ? 'active' : 'inactive',
        createdBy: '',
        createdAt: DateTime.now(),
      );
      bloc.add(AddProductRequested(product));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProductBloc, ProductState>(
      listener: (context, state) {
        if (state.status == ProductStatus.saved) {
          sl<InventoryRefreshCubit>().productsChanged(widget.ctx.shopId);
          AppUtils.showSnackBar(
            context,
            MsgType.success,
            _isEditing ? 'Product updated' : 'Product added',
          );
          Navigator.of(context).pop(true);
        } else if (state.status == ProductStatus.failure) {
          AppUtils.showSnackBar(
            context,
            MsgType.error,
            state.errorMessage ?? 'Error',
          );
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: Text(_isEditing ? 'Edit Product' : 'Add Product'),
          elevation: 0,
          backgroundColor: AppColors.background,
          foregroundColor: AppColors.textPrimary,
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _FormSection(
                    title: 'Product identity',
                    subtitle:
                        'Core catalogue fields used across purchases and sales.',
                    children: [
                      CustomTextField(
                        controller: _name,
                        labelText: 'Product name',
                        hintText: 'Enter product name',
                        icon: Icons.inventory_2_outlined,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Product name is required'
                            : null,
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _sku,
                              labelText: 'SKU',
                              hintText: _generatingSku
                                  ? 'Generating SKU...'
                                  : 'SKU code',
                              icon: Icons.qr_code_2_rounded,
                              enabled: !_isEditing,
                              suffixIcon: _isEditing
                                  ? const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 18,
                                      color: AppColors.muted,
                                    )
                                  : null,
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'SKU is required'
                                  : null,
                            ),
                          ),
                          if (!_isEditing) ...[
                            const SizedBox(width: 8),
                            SizedBox(
                              width: 74,
                              height: 56,
                              child: CustomButton(
                                text: 'Auto',
                                onPressed: _autoSku,
                                isLoading: _generatingSku,
                                isOutlined: true,
                                minWidth: 64,
                                minHeight: 56,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _barcode,
                        labelText: 'Barcode',
                        hintText: 'Optional',
                        icon: Icons.barcode_reader,
                        isRequired: false,
                        validator: (_) => null,
                      ),
                      const SizedBox(height: 14),
                      _CategoryDropdown(
                        value: _categoryId,
                        onChanged: (id) => setState(() => _categoryId = id),
                      ),
                      const SizedBox(height: 14),
                      CustomTextField(
                        controller: _brand,
                        labelText: 'Brand',
                        hintText: 'Optional',
                        icon: Icons.sell_outlined,
                        isRequired: false,
                        validator: (_) => null,
                      ),
                      const SizedBox(height: 14),
                      _UnitDropdown(
                        value: _unitId,
                        onChanged: (id) => setState(() => _unitId = id),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _FormSection(
                    title: 'Preferred supplier',
                    subtitle: _suppliers.isEmpty
                        ? 'Optional. Add a supplier for quicker purchasing later.'
                        : 'Optional. Select an existing supplier or type a new one.',
                    children: [
                      SupplierFields(
                        suppliers: _suppliers,
                        initialName: _supplierName,
                        initialPhone: _supplierPhone,
                        onChanged: (value) {
                          _supplierName = value.name;
                          _supplierPhone = value.phone;
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _FormSection(
                    title: 'Sales & stock settings',
                    subtitle:
                        'Inventory quantity and average cost are maintained from purchases.',
                    children: [
                      if (_isEditing) ...[
                        _StockSummary(product: widget.product!),
                        const SizedBox(height: 14),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: CustomTextField(
                              controller: _selling,
                              labelText: 'Selling price',
                              hintText: '0.00',
                              icon: Icons.local_offer_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) {
                                final parsed = double.tryParse(
                                  value?.trim() ?? '',
                                );
                                return parsed != null && parsed < 0
                                    ? 'Cannot be negative'
                                    : null;
                              },
                              isRequired: false,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: CustomTextField(
                              controller: _minStock,
                              labelText: 'Low-stock alert',
                              hintText: '0',
                              icon: Icons.notifications_active_outlined,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              validator: (value) {
                                final parsed = double.tryParse(
                                  value?.trim() ?? '',
                                );
                                return parsed != null && parsed < 0
                                    ? 'Cannot be negative'
                                    : null;
                              },
                              isRequired: false,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _SwitchRow(
                        label: 'Taxable',
                        subtitle: 'Apply tax when selling this product',
                        value: _taxable,
                        onChanged: (v) => setState(() => _taxable = v),
                      ),
                      _SwitchRow(
                        label: 'Active',
                        subtitle:
                            'Allow this product in new sales and purchases',
                        value: _active,
                        onChanged: (v) => setState(() => _active = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  BlocBuilder<ProductBloc, ProductState>(
                    builder: (context, state) => CustomButton(
                      text: _isEditing ? 'Save Changes' : 'Create Product',
                      icon: _isEditing
                          ? Icons.save_outlined
                          : Icons.check_circle_outline,
                      onPressed: _submit,
                      isLoading: state.status == ProductStatus.saving,
                      minHeight: 54,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  const _FormSection({
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 15, 16, 16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: textTheme.bodyTextLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 16),
          ...children,
        ],
      ),
    );
  }
}

class _StockSummary extends StatelessWidget {
  const _StockSummary({required this.product});

  final ProductEntity product;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          const Icon(Icons.inventory_2_outlined, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: _StockMetric(
              label: 'Current stock',
              value: _quantity(product.currentStock),
            ),
          ),
          Container(width: 1, height: 34, color: AppColors.divider),
          const SizedBox(width: 12),
          Expanded(
            child: _StockMetric(
              label: 'Average cost',
              value: formatCurrency(product.purchasePrice),
            ),
          ),
        ],
      ),
    );
  }
}

class _StockMetric extends StatelessWidget {
  const _StockMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
        ),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      ],
    );
  }
}

class _CategoryDropdown extends StatelessWidget {
  const _CategoryDropdown({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CategoryBloc, CategoryState>(
      builder: (context, state) {
        final cats = state.activeCategories;
        return CustomDropdown<CategoryEntity>(
          labelText: 'Category',
          hintText: cats.isEmpty ? 'No categories yet' : 'Select category',
          icon: Icons.category_outlined,
          isRequired: false,
          items: cats,
          value: value == null
              ? null
              : cats
                    .where((c) => c.id == value)
                    .cast<CategoryEntity?>()
                    .firstWhere((c) => true, orElse: () => null),
          itemLabelBuilder: (c) => c.name,
          onChanged: (c) => onChanged(c?.id),
          validator: (_) => null,
        );
      },
    );
  }
}

class _UnitDropdown extends StatelessWidget {
  const _UnitDropdown({required this.value, required this.onChanged});

  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<UnitBloc, UnitState>(
      builder: (context, state) {
        final units = state.activeUnits;
        return CustomDropdown<UnitEntity>(
          labelText: 'Unit',
          hintText: units.isEmpty ? 'No units' : 'Select unit',
          icon: Icons.straighten_rounded,
          items: units,
          value: value == null
              ? null
              : units
                    .where((u) => u.id == value)
                    .cast<UnitEntity?>()
                    .firstWhere((u) => true, orElse: () => null),
          itemLabelBuilder: (u) => '${u.name} (${u.shortName})',
          onChanged: (u) => onChanged(u?.id),
          validator: (_) => null,
        );
      },
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodyTextMedium?.copyWith(
                    fontWeight: FontWeight.w700,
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
          CustomSwitchWidget(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

String _quantity(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
