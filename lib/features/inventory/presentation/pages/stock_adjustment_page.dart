import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/entities/stock_movement_entity.dart';
import '../../domain/repositories/inventory_ledger_repository.dart';
import '../bloc/inventory_refresh_cubit.dart';
import '../inventory_context.dart';

class StockAdjustmentPage extends StatefulWidget {
  const StockAdjustmentPage({super.key, required this.product});

  final ProductEntity product;

  @override
  State<StockAdjustmentPage> createState() => _StockAdjustmentPageState();
}

class _StockAdjustmentPageState extends State<StockAdjustmentPage> {
  final _counted = TextEditingController();
  final _note = TextEditingController();
  String? _reason;
  bool _saving = false;

  static const _reasons = [
    'Physical count',
    'Damaged stock',
    'Expired stock',
    'Lost or stolen',
    'Data correction',
    'Other',
  ];

  @override
  void initState() {
    super.initState();
    _counted.text = _qty(widget.product.currentStock);
  }

  @override
  void dispose() {
    _counted.dispose();
    _note.dispose();
    super.dispose();
  }

  double? get _countedValue => double.tryParse(_counted.text.trim());
  double get _difference =>
      (_countedValue ?? widget.product.currentStock) -
      widget.product.currentStock;

  Future<void> _submit() async {
    final counted = _countedValue;
    if (counted == null || !counted.isFinite || counted < 0) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Enter a valid counted quantity',
      );
      return;
    }
    if (_reason == null) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Select an adjustment reason',
      );
      return;
    }
    setState(() => _saving = true);
    final inventory = InventoryContext.of(context);
    final result = await sl<InventoryLedgerRepository>().postAdjustment(
      StockAdjustmentRequest(
        businessId: inventory.businessId,
        shopId: inventory.shopId,
        productId: widget.product.id,
        countedQuantity: counted,
        reason: _reason!,
        note: _note.text,
        idempotencyKey:
            '${widget.product.id}_${DateTime.now().microsecondsSinceEpoch}',
      ),
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() => _saving = false);
        AppUtils.showSnackBar(context, MsgType.error, failure.message);
      },
      (_) {
        sl<InventoryRefreshCubit>().productsChanged(inventory.shopId);
        AppUtils.showSnackBar(
          context,
          MsgType.success,
          'Stock adjustment posted',
        );
        Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final gain = _difference >= 0;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Stock Count'),
        backgroundColor: AppColors.background,
      ),
      bottomNavigationBar: SizedBox(
        height: 120,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: CustomButton(
              text: 'Post Adjustment',
              icon: Icons.fact_check_outlined,
              onPressed: _submit,
              isLoading: _saving,
              minHeight: 52,
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            widget.product.name,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            '${_qty(widget.product.currentStock)} expected in stock',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          CustomTextField(
            controller: _counted,
            labelText: 'Counted quantity',
            icon: Icons.pin_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            validator: (_) => null,
          ),
          const SizedBox(height: 14),
          CustomDropdown<String>(
            labelText: 'Reason',
            icon: Icons.rule_outlined,
            value: _reason,
            items: _reasons,
            onChanged: (value) => setState(() => _reason = value),
          ),
          const SizedBox(height: 14),
          CustomTextField(
            controller: _note,
            labelText: 'Note',
            hintText: 'Optional supporting details',
            icon: Icons.notes_rounded,
            minLines: 2,
            maxLines: 3,
            isRequired: false,
            validator: (_) => null,
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: [
                _row('Expected', _qty(widget.product.currentStock)),
                const SizedBox(height: 10),
                _row(
                  'Counted',
                  _countedValue == null ? '—' : _qty(_countedValue!),
                ),
                const Divider(height: 22),
                _row(
                  gain ? 'Stock gain' : 'Stock loss',
                  '${gain ? '+' : ''}${_qty(_difference)}',
                  color: gain ? AppColors.success : AppColors.danger,
                  bold: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, String value, {Color? color, bool bold = false}) {
    return Row(
      children: [
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

String _qty(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);
