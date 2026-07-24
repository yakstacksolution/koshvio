import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_switch.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../../media/presentation/media_library_sheet.dart';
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
  late final _purchase = TextEditingController(
    text: widget.product == null
        ? ''
        : widget.product!.purchasePrice.toStringAsFixed(2),
  );
  late final _selling = TextEditingController(
    text: widget.product == null
        ? ''
        : widget.product!.sellingPrice.toStringAsFixed(2),
  );
  late final _opening = TextEditingController(
    text: widget.product == null
        ? ''
        : widget.product!.openingStock.toStringAsFixed(0),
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
  String? _imageUrl;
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
      _imageUrl = p.imageUrl;
    } else {
      // New product: pre-fill an auto-generated SKU on open so the user doesn't
      // have to tap the auto button (they can still edit or regenerate it).
      WidgetsBinding.instance.addPostFrameCallback((_) => _autoSku());
    }
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _sku,
      _barcode,
      _brand,
      _purchase,
      _selling,
      _opening,
      _minStock,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ignore: unused_element  // image section temporarily disabled
  Future<void> _pickImage() async {
    final currentUrl = _imageUrl;
    final selected = await showVendorMediaLibrarySheet(
      context: context,
      allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'gif'],
      allowMultiple: false,
      title: 'Select Product Photo',
      subtitle: 'Choose an image from your media library or add a new photo.',
      initiallySelected: currentUrl == null || currentUrl.isEmpty
          ? const <UploadRef>[]
          : <UploadRef>[
              UploadRef(name: 'Product photo', remoteUrl: currentUrl),
            ],
    );
    if (!mounted || selected == null || selected.isEmpty) return;
    setState(() => _imageUrl = selected.first.remoteUrl);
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

  double _num(TextEditingController c) => double.tryParse(c.text.trim()) ?? 0;

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_unitId == null) {
      AppUtils.showSnackBar(context, MsgType.error, 'Please select a unit');
      return;
    }
    if (!_isEditing && _num(_opening) > 0 && _num(_purchase) <= 0) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Enter a purchase price for the opening stock',
      );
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
          'unit_id': _unitId,
          'selling_price': _num(_selling),
          'min_stock_level': _num(_minStock),
          'taxable': _taxable,
          'tracks_batches': _tracksBatches,
          'status': _active ? 'active' : 'inactive',
          'image_url': _imageUrl,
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
        unitId: _unitId!,
        imageUrl: _imageUrl,
        purchasePrice: _num(_purchase),
        sellingPrice: _num(_selling),
        openingStock: _num(_opening),
        inventoryValue: _num(_opening) * _num(_purchase),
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Image section temporarily disabled.
                  // _ImagePicker(imageUrl: _imageUrl, onTap: _pickImage),
                  // const SizedBox(height: 20),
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
                              ? 'Generating SKU…'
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
                          width: 72,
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
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: CustomTextField(
                          controller: _purchase,
                          labelText: _isEditing
                              ? 'Average cost'
                              : 'Purchase price',
                          hintText: '0.00',
                          icon: Icons.payments_outlined,
                          keyboardType: TextInputType.number,
                          readOnly: _isEditing,
                          validator: (_) => null,
                          isRequired: false,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: CustomTextField(
                          controller: _selling,
                          labelText: 'Selling price',
                          hintText: '0.00',
                          icon: Icons.local_offer_outlined,
                          keyboardType: TextInputType.number,
                          validator: (_) => null,
                          isRequired: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      if (!_isEditing) ...[
                        Expanded(
                          child: CustomTextField(
                            controller: _opening,
                            labelText: 'Opening stock',
                            hintText: '0',
                            icon: Icons.inventory_outlined,
                            keyboardType: TextInputType.number,
                            validator: (_) => null,
                            isRequired: false,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: CustomTextField(
                          controller: _minStock,
                          labelText: 'Min stock level',
                          hintText: '0',
                          icon: Icons.notifications_active_outlined,
                          keyboardType: TextInputType.number,
                          validator: (_) => null,
                          isRequired: false,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _SwitchRow(
                    label: 'Taxable',
                    value: _taxable,
                    onChanged: (v) => setState(() => _taxable = v),
                  ),
                  _SwitchRow(
                    label: 'Track batches & expiry',
                    value: _tracksBatches,
                    onChanged: (v) => setState(() => _tracksBatches = v),
                  ),
                  _SwitchRow(
                    label: 'Active',
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
                  ),
                  const SizedBox(height: 20),
                  BlocBuilder<ProductBloc, ProductState>(
                    builder: (context, state) => CustomButton(
                      text: _isEditing ? 'Save Changes' : 'Add Product',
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

// ignore: unused_element  // image section temporarily disabled
class _ImagePicker extends StatelessWidget {
  const _ImagePicker({required this.imageUrl, required this.onTap});

  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (imageUrl != null && imageUrl!.isNotEmpty) {
      child = Image.network(imageUrl!, fit: BoxFit.cover);
    } else {
      child = const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.add_a_photo_outlined, color: AppColors.muted, size: 30),
          SizedBox(height: 6),
          Text('Add photo', style: TextStyle(color: AppColors.textSecondary)),
        ],
      );
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 130,
        width: 130,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      ),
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
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: KoshvioTheme.getTextTheme(
                context,
              ).bodyTextMedium?.copyWith(fontWeight: FontWeight.w500),
            ),
          ),
          CustomSwitchWidget(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
