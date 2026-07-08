import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/repositories/product_repository.dart';
import '../../domain/services/inventory_costing.dart';

enum StockActionType { restock, sale }

Future<bool> showStockActionSheet({
  required BuildContext context,
  required ProductEntity product,
  required StockActionType type,
}) async {
  return await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _StockActionSheet(product: product, type: type),
      ) ??
      false;
}

class _StockActionSheet extends StatefulWidget {
  const _StockActionSheet({required this.product, required this.type});

  final ProductEntity product;
  final StockActionType type;

  @override
  State<_StockActionSheet> createState() => _StockActionSheetState();
}

class _StockActionSheetState extends State<_StockActionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  late final TextEditingController _unitPrice;
  bool _saving = false;

  bool get _isRestock => widget.type == StockActionType.restock;

  @override
  void initState() {
    super.initState();
    _unitPrice = TextEditingController(
      text: _isRestock ? '' : widget.product.sellingPrice.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _quantity.dispose();
    _unitPrice.dispose();
    _note.dispose();
    super.dispose();
  }

  double? _number(TextEditingController controller) {
    return double.tryParse(controller.text.trim());
  }

  String? _positiveNumber(String? value, String label) {
    final number = double.tryParse(value?.trim() ?? '');
    if (number == null || !number.isFinite || number <= 0) {
      return '$label must be greater than zero';
    }
    return null;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final quantity = _number(_quantity)!;
    final unitPrice = _number(_unitPrice)!;
    if (!_isRestock && quantity > widget.product.currentStock) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Only ${_formatQuantity(widget.product.currentStock)} units are in stock',
      );
      return;
    }

    setState(() => _saving = true);
    final repository = sl<ProductRepository>();
    final result = _isRestock
        ? await repository.restockProduct(
            productId: widget.product.id,
            quantity: quantity,
            unitCost: unitPrice,
            note: _note.text,
          )
        : await repository.sellProduct(
            productId: widget.product.id,
            quantity: quantity,
            unitSellingPrice: unitPrice,
            note: _note.text,
          );

    if (!mounted) return;
    result.fold((failure) {
      setState(() => _saving = false);
      AppUtils.showSnackBar(context, MsgType.error, failure.message);
    }, (_) => Navigator.of(context).pop(true));
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.9,
      ),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        bottom: true,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + keyboardInset),
          child: Form(
            key: _formKey,
            child: Column(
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
                Text(
                  _isRestock ? 'Restock Product' : 'Record Sale',
                  style: textTheme.headingSubTitle?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${widget.product.name} · ${_formatQuantity(widget.product.currentStock)} in stock',
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 20),
                CustomTextField(
                  controller: _quantity,
                  labelText: 'Quantity',
                  hintText: '0',
                  icon: _isRestock
                      ? Icons.add_box_outlined
                      : Icons.shopping_cart_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) => _positiveNumber(value, 'Quantity'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _unitPrice,
                  labelText: _isRestock
                      ? 'Purchase cost per unit'
                      : 'Selling price per unit',
                  hintText: '0.00',
                  icon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) => _positiveNumber(value, 'Unit price'),
                  onChanged: (_) => setState(() {}),
                ),
                const SizedBox(height: 16),
                CustomTextField(
                  controller: _note,
                  labelText: 'Note',
                  hintText: _isRestock
                      ? 'Supplier or purchase reference'
                      : 'Customer or sale reference',
                  icon: Icons.notes_rounded,
                  isRequired: false,
                  validator: (_) => null,
                ),
                const SizedBox(height: 16),
                _CostPreview(
                  product: widget.product,
                  type: widget.type,
                  quantity: _number(_quantity),
                  unitPrice: _number(_unitPrice),
                ),
                const SizedBox(height: 20),
                CustomButton(
                  text: _isRestock ? 'Add Stock' : 'Confirm Sale',
                  icon: _isRestock
                      ? Icons.add_circle_outline
                      : Icons.check_circle_outline,
                  onPressed: _submit,
                  isLoading: _saving,
                  minHeight: 54,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CostPreview extends StatelessWidget {
  const _CostPreview({
    required this.product,
    required this.type,
    required this.quantity,
    required this.unitPrice,
  });

  final ProductEntity product;
  final StockActionType type;
  final double? quantity;
  final double? unitPrice;

  @override
  Widget build(BuildContext context) {
    final valid =
        quantity != null &&
        quantity!.isFinite &&
        quantity! > 0 &&
        unitPrice != null &&
        unitPrice!.isFinite &&
        unitPrice! > 0;
    if (!valid) {
      return _PreviewCard(
        rows: [
          ('Current average cost', product.purchasePrice.toStringAsFixed(2)),
          ('Current stock value', product.stockValue.toStringAsFixed(2)),
        ],
      );
    }

    try {
      if (type == StockActionType.restock) {
        final result = InventoryCosting.restock(
          currentQuantity: product.currentStock,
          currentAverageUnitCost: product.purchasePrice,
          currentInventoryValue: product.stockValue,
          addedQuantity: quantity!,
          addedUnitCost: unitPrice!,
        );
        return _PreviewCard(
          rows: [
            ('Stock after restock', _formatQuantity(result.quantity)),
            ('New average cost', result.averageUnitCost.toStringAsFixed(2)),
            ('New stock value', result.inventoryValue.toStringAsFixed(2)),
          ],
        );
      }

      final result = InventoryCosting.sell(
        currentQuantity: product.currentStock,
        currentAverageUnitCost: product.purchasePrice,
        currentInventoryValue: product.stockValue,
        soldQuantity: quantity!,
        sellingUnitPrice: unitPrice!,
      );
      return _PreviewCard(
        rows: [
          ('Stock after sale', _formatQuantity(result.quantity)),
          ('Sale revenue', result.revenue.toStringAsFixed(2)),
          ('Cost of goods sold', result.costOfGoodsSold.toStringAsFixed(2)),
          ('Gross profit', result.grossProfit.toStringAsFixed(2)),
        ],
      );
    } on Object catch (error) {
      return _PreviewCard(
        rows: [
          ('Cannot continue', error.toString().replaceFirst('Bad state: ', '')),
        ],
        isError: true,
      );
    }
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard({required this.rows, this.isError = false});

  final List<(String, String)> rows;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isError ? AppColors.cashOutLight : AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isError ? AppColors.danger : AppColors.border,
        ),
      ),
      child: Column(
        children: [
          for (int index = 0; index < rows.length; index++) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    rows[index].$1,
                    style: textTheme.bodyTextSmall?.copyWith(
                      color: isError
                          ? AppColors.danger
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  rows[index].$2,
                  style: textTheme.bodyTextMedium?.copyWith(
                    color: isError ? AppColors.danger : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (index != rows.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

String _formatQuantity(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}
