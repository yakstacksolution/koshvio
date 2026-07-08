import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../../inventory/presentation/inventory_context.dart';
import '../../domain/entities/sale_entity.dart';
import '../../domain/repositories/sales_repository.dart';
import '../../domain/services/sale_calculator.dart';

class SaleCheckoutPage extends StatefulWidget {
  const SaleCheckoutPage({
    super.key,
    required this.contextData,
    required this.initialItems,
  });

  final InventoryContext contextData;
  final List<SaleLineInput> initialItems;

  @override
  State<SaleCheckoutPage> createState() => _SaleCheckoutPageState();
}

class _SaleCheckoutPageState extends State<SaleCheckoutPage> {
  final _discount = TextEditingController(text: '0');
  final _tax = TextEditingController(text: '0');
  final _paidAmount = TextEditingController(text: '0');
  final _customer = TextEditingController();
  final _note = TextEditingController();
  late List<SaleLineInput> _items;
  String _paymentChoice = 'paid';
  String _paymentMethod = 'cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _items = List.of(widget.initialItems);
  }

  @override
  void dispose() {
    _discount.dispose();
    _tax.dispose();
    _paidAmount.dispose();
    _customer.dispose();
    _note.dispose();
    super.dispose();
  }

  double _value(TextEditingController controller) {
    return double.tryParse(controller.text.trim()) ?? 0;
  }

  SaleCalculation? get _calculation {
    if (_items.isEmpty) return null;
    try {
      final inputs = _items
          .map(
            (item) => SaleCalculationInput(
              quantity: item.quantity,
              unitSellingPrice: item.unitSellingPrice,
              unitCost: item.estimatedUnitCost,
            ),
          )
          .toList();
      final base = SaleCalculator.calculate(
        lines: inputs,
        discount: _value(_discount),
        tax: _value(_tax),
        paidAmount: 0,
      );
      final paidAmount = switch (_paymentChoice) {
        'paid' => base.totalAmount,
        'unpaid' => 0.0,
        _ => _value(_paidAmount),
      };
      return SaleCalculator.calculate(
        lines: inputs,
        discount: _value(_discount),
        tax: _value(_tax),
        paidAmount: paidAmount,
      );
    } on Object {
      return null;
    }
  }

  Future<void> _editItem(int index) async {
    final item = _items[index];
    final quantity = TextEditingController(text: _quantity(item.quantity));
    final price = TextEditingController(
      text: item.unitSellingPrice.toStringAsFixed(2),
    );

    final updated = await showDialog<SaleLineInput>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(item.productName),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomTextField(
              controller: quantity,
              labelText: 'Quantity',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (_) => null,
            ),
            const SizedBox(height: 16),
            CustomTextField(
              controller: price,
              labelText: 'Selling price',
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              validator: (_) => null,
            ),
            const SizedBox(height: 8),
            Text(
              '${_quantity(item.availableStock)} available',
              style: KoshvioTheme.getTextTheme(
                dialogContext,
              ).bodyTextSmall?.copyWith(color: AppColors.textSecondary),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final nextQuantity = double.tryParse(quantity.text.trim());
              final nextPrice = double.tryParse(price.text.trim());
              if (nextQuantity == null ||
                  nextQuantity <= 0 ||
                  nextQuantity > item.availableStock ||
                  nextPrice == null ||
                  nextPrice < 0) {
                AppUtils.showSnackBar(
                  dialogContext,
                  MsgType.error,
                  'Enter a valid quantity and price',
                );
                return;
              }
              Navigator.of(dialogContext).pop(
                item.copyWith(
                  quantity: nextQuantity,
                  unitSellingPrice: nextPrice,
                ),
              );
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    quantity.dispose();
    price.dispose();
    if (updated != null) {
      setState(() => _items[index] = updated);
    }
  }

  Future<void> _submit() async {
    final calculation = _calculation;
    if (_items.isEmpty || calculation == null) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Review the sale amounts before saving',
      );
      return;
    }

    setState(() => _saving = true);
    final result = await sl<SalesRepository>().createSale(
      CreateSaleRequest(
        businessId: widget.contextData.businessId,
        shopId: widget.contextData.shopId,
        items: _items,
        discount: calculation.discount,
        tax: calculation.tax,
        paidAmount: calculation.paidAmount,
        paymentMethod: _paymentMethod,
        customerName: _customer.text,
        note: _note.text,
      ),
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() => _saving = false);
        AppUtils.showSnackBar(context, MsgType.error, failure.message);
      },
      (sale) {
        AppUtils.showSnackBar(
          context,
          MsgType.success,
          '${sale.saleNumber} recorded successfully',
        );
        Navigator.of(context).pop(true);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final calculation = _calculation;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Review Sale'),
            Text(
              '${_items.length} product${_items.length == 1 ? '' : 's'}',
              style: KoshvioTheme.getTextTheme(context).bodyTextSmall?.copyWith(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        backgroundColor: AppColors.background,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.card,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: SafeArea(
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
                        'TOTAL',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                        ),
                      ),
                      Text(
                        calculation?.totalAmount.toStringAsFixed(2) ?? '—',
                        style: KoshvioTheme.getTextTheme(context)
                            .headingSubTitle
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      if ((calculation?.balanceDue ?? 0) > 0)
                        Text(
                          '${calculation!.balanceDue.toStringAsFixed(2)} due',
                          style: const TextStyle(
                            color: AppColors.warning,
                            fontSize: 11,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 174,
                  height: 52,
                  child: CustomButton(
                    text: 'Complete Sale',
                    icon: Icons.check_rounded,
                    onPressed: calculation == null ? null : _submit,
                    isLoading: _saving,
                    minHeight: 52,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _CheckoutSection(
            title: 'Order items',
            icon: Icons.shopping_bag_outlined,
            trailing: Text(
              '${_quantity(_items.fold<double>(0, (sum, item) => sum + item.quantity))} units',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            child: Column(
              children: [
                for (var index = 0; index < _items.length; index++) ...[
                  _CheckoutItem(
                    item: _items[index],
                    onEdit: () => _editItem(index),
                    onRemove: () => setState(() => _items.removeAt(index)),
                  ),
                  if (index != _items.length - 1)
                    const Divider(height: 18, color: AppColors.border),
                ],
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 20),
                    child: Text('No products in this sale'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _CheckoutSection(
            title: 'Price adjustments',
            icon: Icons.tune_rounded,
            child: Row(
              children: [
                Expanded(
                  child: CustomTextField(
                    controller: _discount,
                    labelText: 'Discount',
                    hintText: '0.00',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    isRequired: false,
                    validator: (_) => null,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: CustomTextField(
                    controller: _tax,
                    labelText: 'Tax',
                    hintText: '0.00',
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    isRequired: false,
                    validator: (_) => null,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _CheckoutSection(
            title: 'Payment',
            icon: Icons.account_balance_wallet_outlined,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'paid',
                      label: Text('Paid'),
                      icon: Icon(Icons.check_circle_outline, size: 17),
                    ),
                    ButtonSegment(value: 'partial', label: Text('Partial')),
                    ButtonSegment(value: 'unpaid', label: Text('Credit')),
                  ],
                  selected: {_paymentChoice},
                  showSelectedIcon: false,
                  onSelectionChanged: (value) => setState(() {
                    _paymentChoice = value.first;
                    if (_paymentChoice == 'unpaid') {
                      _paymentMethod = 'credit';
                    } else if (_paymentMethod == 'credit') {
                      _paymentMethod = 'cash';
                    }
                  }),
                ),
                if (_paymentChoice == 'partial') ...[
                  const SizedBox(height: 14),
                  CustomTextField(
                    controller: _paidAmount,
                    labelText: 'Amount received',
                    hintText: '0.00',
                    icon: Icons.payments_outlined,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    validator: (_) => null,
                    onChanged: (_) => setState(() {}),
                  ),
                ],
                const SizedBox(height: 14),
                if (_paymentChoice == 'unpaid')
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.warning.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.schedule_rounded, color: AppColors.warning),
                        SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            'The full amount will be recorded as customer credit.',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final method in const [
                        ('cash', 'Cash', Icons.payments_outlined),
                        ('card', 'Card', Icons.credit_card_rounded),
                        ('bank', 'Bank', Icons.account_balance_outlined),
                        ('digital', 'Wallet', Icons.wallet_outlined),
                      ])
                        ChoiceChip(
                          avatar: Icon(method.$3, size: 17),
                          label: Text(method.$2),
                          selected: _paymentMethod == method.$1,
                          onSelected: (_) =>
                              setState(() => _paymentMethod = method.$1),
                        ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _CheckoutSection(
            title: 'Customer details',
            icon: Icons.person_outline_rounded,
            initiallyExpanded: false,
            collapsible: true,
            child: Column(
              children: [
                CustomTextField(
                  controller: _customer,
                  labelText: 'Customer name',
                  isRequired: false,
                  validator: (_) => null,
                ),
                const SizedBox(height: 14),
                CustomTextField(
                  controller: _note,
                  labelText: 'Sale note',
                  isRequired: false,
                  validator: (_) => null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _TotalsCard(calculation: calculation),
        ],
      ),
    );
  }
}

class _CheckoutSection extends StatefulWidget {
  const _CheckoutSection({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
    this.collapsible = false,
    this.initiallyExpanded = true,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;
  final bool collapsible;
  final bool initiallyExpanded;

  @override
  State<_CheckoutSection> createState() => _CheckoutSectionState();
}

class _CheckoutSectionState extends State<_CheckoutSection> {
  late bool _expanded = widget.initiallyExpanded;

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
          InkWell(
            onTap: widget.collapsible
                ? () => setState(() => _expanded = !_expanded)
                : null,
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    widget.icon,
                    size: 18,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (widget.trailing != null) widget.trailing!,
                if (widget.collapsible)
                  Icon(
                    _expanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textSecondary,
                  ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            child: !_expanded
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: widget.child,
                  ),
          ),
        ],
      ),
    );
  }
}

class _CheckoutItem extends StatelessWidget {
  const _CheckoutItem({
    required this.item,
    required this.onEdit,
    required this.onRemove,
  });

  final SaleLineInput item;
  final VoidCallback onEdit;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Row(
      children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Text(
            _quantity(item.quantity),
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.productName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyTextMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${item.unitSellingPrice.toStringAsFixed(2)} each',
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
            Text(
              (item.quantity * item.unitSellingPrice).toStringAsFixed(2),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  onTap: onEdit,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Text(
                      'Edit',
                      style: TextStyle(
                        color: AppColors.primaryDark,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                InkWell(
                  onTap: onRemove,
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.danger,
                      size: 18,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({required this.calculation});

  final SaleCalculation? calculation;

  @override
  Widget build(BuildContext context) {
    final value = calculation;
    if (value == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Check discount, tax, and payment amounts.'),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _TotalRow('Subtotal', value.subtotal),
            _TotalRow('Discount', -value.discount),
            _TotalRow('Tax', value.tax),
            const Divider(),
            _TotalRow('Total', value.totalAmount, emphasized: true),
            _TotalRow('COGS', value.costOfGoodsSold),
            _TotalRow(
              value.grossProfit >= 0 ? 'Gross profit' : 'Gross loss',
              value.grossProfit.abs(),
              emphasized: true,
              color: value.grossProfit >= 0
                  ? AppColors.success
                  : AppColors.danger,
            ),
            const Divider(),
            _TotalRow('Paid', value.paidAmount),
            _TotalRow('Balance due', value.balanceDue),
          ],
        ),
      ),
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow(
    this.label,
    this.value, {
    this.emphasized = false,
    this.color,
  });

  final String label;
  final double value;
  final bool emphasized;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value.toStringAsFixed(2),
            style: TextStyle(
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

String _quantity(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}
