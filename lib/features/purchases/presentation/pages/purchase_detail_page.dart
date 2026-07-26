import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_dropdown.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../injection_container.dart';
import '../../../members/domain/entities/member_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/purchase_entity.dart';
import '../../domain/repositories/purchase_repository.dart';

class PurchaseDetailPage extends StatelessWidget {
  const PurchaseDetailPage({super.key, required this.purchase});

  final PurchaseEntity purchase;

  @override
  Widget build(BuildContext context) {
    final supplier = purchase.supplierName?.trim();
    final phone = purchase.supplierPhone?.trim();
    final note = purchase.note?.trim();
    final shop = context.watch<ShopBloc>().state.activeShop;
    final canStockIn = shop?.can(MemberPermission.stockIn) ?? true;
    final canAdjust = shop?.can(MemberPermission.adjustStock) ?? true;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Purchase Details',
        actions: [
          if (canAdjust &&
              ['posted', 'partially_returned'].contains(purchase.status))
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'return') _returnPurchase(context);
                if (value == 'void') _voidPurchase(context);
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'return',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.keyboard_return_rounded),
                    title: Text('Return stock'),
                  ),
                ),
                if (purchase.status == 'posted')
                  const PopupMenuItem(
                    value: 'void',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.cancel_outlined,
                        color: AppColors.danger,
                      ),
                      title: Text('Void purchase'),
                    ),
                  ),
              ],
            ),
        ],
      ),
      bottomNavigationBar:
          purchase.balanceDue <= 0 ||
              !canStockIn ||
              !['posted', 'partially_returned'].contains(purchase.status)
          ? null
          : Container(
              height: 120,
              decoration: const BoxDecoration(
                color: AppColors.card,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: CustomButton(
                    text:
                        'Pay Balance • ${formatCurrency(purchase.balanceDue)}',
                    icon: Icons.payments_outlined,
                    onPressed: () => _recordPayment(context),
                    minHeight: 52,
                    borderRadius: 12,
                  ),
                ),
              ),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _PurchaseHeader(purchase: purchase),
          const SizedBox(height: 14),
          _DetailSection(
            title: 'Supplier',
            icon: Icons.local_shipping_outlined,
            child: supplier == null || supplier.isEmpty
                ? const Text(
                    'No supplier recorded',
                    style: TextStyle(color: AppColors.textSecondary),
                  )
                : Column(
                    children: [
                      _DetailRow(label: 'Supplier name', value: supplier),
                      if (phone != null && phone.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _DetailRow(label: 'Phone number', value: phone),
                      ],
                    ],
                  ),
          ),
          if (purchase.payments.isNotEmpty) ...[
            const SizedBox(height: 14),
            _DetailSection(
              title: 'Payment history',
              icon: Icons.history_rounded,
              child: Column(
                children: [
                  for (
                    var index = 0;
                    index < purchase.payments.length;
                    index++
                  ) ...[
                    _PaymentRow(payment: purchase.payments[index]),
                    if (index != purchase.payments.length - 1)
                      const Divider(height: 20, color: AppColors.border),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 14),
          _DetailSection(
            title: 'Received items',
            icon: Icons.inventory_2_outlined,
            trailing: Text(
              '${purchase.items.length} product${purchase.items.length == 1 ? '' : 's'}',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Column(
              children: [
                for (var index = 0; index < purchase.items.length; index++) ...[
                  _PurchaseItemRow(item: purchase.items[index]),
                  if (index != purchase.items.length - 1)
                    const Divider(height: 22, color: AppColors.border),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _DetailSection(
            title: 'Payment summary',
            icon: Icons.receipt_long_outlined,
            child: Column(
              children: [
                _DetailRow(
                  label: 'Subtotal',
                  value: formatCurrency(purchase.subtotal),
                ),
                if (purchase.discount > 0) ...[
                  const SizedBox(height: 10),
                  _DetailRow(
                    label: 'Discount',
                    value: '- ${formatCurrency(purchase.discount)}',
                  ),
                ],
                if (purchase.tax > 0) ...[
                  const SizedBox(height: 10),
                  _DetailRow(label: 'Tax', value: formatCurrency(purchase.tax)),
                ],
                const Divider(height: 24, color: AppColors.border),
                _DetailRow(
                  label: 'Purchase total',
                  value: formatCurrency(purchase.totalAmount),
                  emphasized: true,
                ),
                const SizedBox(height: 12),
                _DetailRow(
                  label: 'Amount paid',
                  value: formatCurrency(purchase.paidAmount),
                ),
                const SizedBox(height: 10),
                _DetailRow(
                  label: 'Balance due',
                  value: formatCurrency(purchase.balanceDue),
                  valueColor: purchase.balanceDue > 0
                      ? AppColors.warning
                      : AppColors.success,
                ),
                const SizedBox(height: 10),
                _DetailRow(
                  label: 'Payment method',
                  value: _titleCase(purchase.paymentMethod),
                ),
              ],
            ),
          ),
          if (note != null && note.isNotEmpty) ...[
            const SizedBox(height: 14),
            _DetailSection(
              title: 'Reference or note',
              icon: Icons.notes_rounded,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(note, style: const TextStyle(height: 1.45)),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _recordPayment(BuildContext context) async {
    final payment = await showDialog<_PurchasePaymentResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PurchasePaymentDialog(purchase: purchase),
    );
    if (payment == null || !context.mounted) return;
    final paidAmount = purchase.paidAmount + payment.amount;
    final balanceDue = (purchase.totalAmount - paidAmount)
        .clamp(0, double.infinity)
        .toDouble();
    final updated = purchase.copyWith(
      paidAmount: paidAmount,
      balanceDue: balanceDue,
      paymentMethod: payment.method,
      paymentStatus: balanceDue <= 0 ? 'paid' : 'partial',
      payments: [
        ...purchase.payments,
        PurchasePaymentEntity(
          amount: payment.amount,
          method: payment.method,
          recordedBy: '',
          recordedAt: DateTime.now(),
        ),
      ],
    );
    AppUtils.showSnackBar(
      context,
      MsgType.success,
      balanceDue <= 0
          ? 'Purchase paid in full'
          : 'Payment recorded successfully',
    );
    Navigator.of(context).pop(updated);
  }

  Future<void> _voidPurchase(BuildContext context) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _ReasonDialog(
        title: 'Void Purchase',
        message:
            'This reverses every received quantity. It is allowed only when sufficient stock is still available.',
      ),
    );
    if (reason == null || !context.mounted) return;
    final result = await sl<PurchaseRepository>().voidPurchase(
      purchaseId: purchase.id,
      reason: reason,
    );
    if (!context.mounted) return;
    result.fold(
      (failure) =>
          AppUtils.showSnackBar(context, MsgType.error, failure.message),
      (_) {
        AppUtils.showSnackBar(context, MsgType.success, 'Purchase voided');
        Navigator.of(context).pop(purchase.copyWith(status: 'voided'));
      },
    );
  }

  Future<void> _returnPurchase(BuildContext context) async {
    final request = await showDialog<_ReturnResult>(
      context: context,
      builder: (_) => _PurchaseReturnDialog(purchase: purchase),
    );
    if (request == null || !context.mounted) return;
    final result = await sl<PurchaseRepository>().returnPurchase(
      purchaseId: purchase.id,
      lines: request.lines,
      reason: request.reason,
    );
    if (!context.mounted) return;
    result.fold(
      (failure) =>
          AppUtils.showSnackBar(context, MsgType.error, failure.message),
      (_) {
        final returned = Map<String, double>.from(purchase.returnedQuantities);
        for (final line in request.lines) {
          returned[line.productId] =
              (returned[line.productId] ?? 0) + line.quantity;
        }
        final fullyReturned = purchase.items.every(
          (item) =>
              (returned[item.productId] ?? 0) + 0.0000001 >= item.quantity,
        );
        AppUtils.showSnackBar(context, MsgType.success, 'Return posted');
        Navigator.of(context).pop(
          purchase.copyWith(
            status: fullyReturned ? 'returned' : 'partially_returned',
            returnedQuantities: returned,
          ),
        );
      },
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({required this.payment});

  final PurchasePaymentEntity payment;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _titleCase(payment.method),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                formatShortDate(payment.recordedAt.toLocal()),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        Text(
          formatCurrency(payment.amount),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({required this.title, required this.message});

  final String title;
  final String message;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          CustomTextField(
            controller: _reason,
            labelText: 'Reason',
            minLines: 2,
            maxLines: 3,
            validator: (_) => null,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            final value = _reason.text.trim();
            if (value.isEmpty) {
              AppUtils.showSnackBar(
                context,
                MsgType.error,
                'Reason is required',
              );
              return;
            }
            Navigator.of(context).pop(value);
          },
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

class _PurchaseReturnDialog extends StatefulWidget {
  const _PurchaseReturnDialog({required this.purchase});

  final PurchaseEntity purchase;

  @override
  State<_PurchaseReturnDialog> createState() => _PurchaseReturnDialogState();
}

class _PurchaseReturnDialogState extends State<_PurchaseReturnDialog> {
  late final Map<String, TextEditingController> _quantities;
  final _reason = TextEditingController();

  @override
  void initState() {
    super.initState();
    _quantities = {
      for (final item in widget.purchase.items)
        item.productId: TextEditingController(text: '0'),
    };
  }

  @override
  void dispose() {
    for (final controller in _quantities.values) {
      controller.dispose();
    }
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    final lines = <PurchaseReturnLine>[];
    for (final item in widget.purchase.items) {
      final quantity =
          double.tryParse(_quantities[item.productId]!.text.trim()) ?? 0;
      final available =
          item.quantity -
          (widget.purchase.returnedQuantities[item.productId] ?? 0);
      if (quantity < 0 || quantity > available) {
        AppUtils.showSnackBar(
          context,
          MsgType.error,
          'Return for ${item.productName} cannot exceed ${_quantity(available)}',
        );
        return;
      }
      if (quantity > 0) {
        lines.add(
          PurchaseReturnLine(productId: item.productId, quantity: quantity),
        );
      }
    }
    if (lines.isEmpty || _reason.text.trim().isEmpty) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Add a return quantity and reason',
      );
      return;
    }
    Navigator.of(
      context,
    ).pop(_ReturnResult(lines: lines, reason: _reason.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Return Purchase Stock'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final item in widget.purchase.items) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.productName,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    SizedBox(
                      width: 90,
                      child: TextField(
                        controller: _quantities[item.productId],
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: InputDecoration(
                          labelText:
                              'Max ${_quantity(item.quantity - (widget.purchase.returnedQuantities[item.productId] ?? 0))}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
              ],
              CustomTextField(
                controller: _reason,
                labelText: 'Return reason',
                minLines: 2,
                maxLines: 3,
                validator: (_) => null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Post Return')),
      ],
    );
  }
}

class _ReturnResult {
  const _ReturnResult({required this.lines, required this.reason});

  final List<PurchaseReturnLine> lines;
  final String reason;
}

class _PurchasePaymentDialog extends StatefulWidget {
  const _PurchasePaymentDialog({required this.purchase});

  final PurchaseEntity purchase;

  @override
  State<_PurchasePaymentDialog> createState() => _PurchasePaymentDialogState();
}

class _PurchasePaymentDialogState extends State<_PurchasePaymentDialog> {
  late final TextEditingController _amount;
  String _method = 'cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.purchase.balanceDue.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amount.text.trim());
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        amount > widget.purchase.balanceDue) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Enter an amount up to ${widget.purchase.balanceDue.toStringAsFixed(2)}',
      );
      return;
    }
    setState(() => _saving = true);
    final result = await sl<PurchaseRepository>().recordPayment(
      purchaseId: widget.purchase.id,
      amount: amount,
      method: _method,
    );
    if (!mounted) return;
    result.fold(
      (failure) {
        setState(() => _saving = false);
        AppUtils.showSnackBar(context, MsgType.error, failure.message);
      },
      (_) => Navigator.of(
        context,
      ).pop(_PurchasePaymentResult(amount: amount, method: _method)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Record Purchase Payment',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                'Outstanding: ${formatCurrency(widget.purchase.balanceDue)}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 18),
              CustomTextField(
                controller: _amount,
                labelText: 'Payment amount',
                icon: Icons.price_check_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                enabled: !_saving,
                validator: (_) => null,
              ),
              const SizedBox(height: 14),
              CustomDropdown<String>(
                labelText: 'Payment method',
                icon: Icons.payments_outlined,
                value: _method,
                enabled: !_saving,
                items: const ['cash', 'online', 'bank', 'cheque'],
                itemLabelBuilder: _titleCase,
                onChanged: (value) {
                  if (value != null) setState(() => _method = value);
                },
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: CustomButton(
                      text: 'Cancel',
                      isOutlined: true,
                      onPressed: _saving
                          ? null
                          : () => Navigator.of(context).pop(),
                      minHeight: 50,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: CustomButton(
                      text: 'Save Payment',
                      icon: Icons.check_rounded,
                      onPressed: _save,
                      isLoading: _saving,
                      minHeight: 50,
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

class _PurchasePaymentResult {
  const _PurchasePaymentResult({required this.amount, required this.method});

  final double amount;
  final String method;
}

class _PurchaseHeader extends StatelessWidget {
  const _PurchaseHeader({required this.purchase});

  final PurchaseEntity purchase;

  @override
  Widget build(BuildContext context) {
    final due = purchase.balanceDue > 0;
    final statusLabel = switch (purchase.status) {
      'voided' => 'Voided',
      'returned' => 'Returned',
      'partially_returned' => 'Partially returned',
      _ => switch (purchase.paymentStatus) {
        'paid' => 'Paid',
        'partial' => 'Partially paid',
        _ => 'Unpaid',
      },
    };
    final statusColor =
        purchase.status == 'voided' || purchase.status == 'returned'
        ? AppColors.danger
        : due
        ? AppColors.warning
        : AppColors.success;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  purchase.purchaseNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusLabel,
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            '${formatShortDate(purchase.createdAt.toLocal())} • '
            '${_shortTime(purchase.createdAt)}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.8),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            'PURCHASE TOTAL',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              letterSpacing: 0.7,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            formatCurrency(purchase.totalAmount),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailSection extends StatelessWidget {
  const _DetailSection({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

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
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: AppColors.primaryDark),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _PurchaseItemRow extends StatelessWidget {
  const _PurchaseItemRow({required this.item});

  final PurchaseItemEntity item;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.productName,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                '${item.sku} • ${_quantity(item.quantity)} × '
                '${formatCurrency(item.unitCost)}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          formatCurrency(item.lineTotal),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool emphasized;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: emphasized
                  ? AppColors.textPrimary
                  : AppColors.textSecondary,
              fontWeight: emphasized ? FontWeight.w700 : FontWeight.w400,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: valueColor ?? AppColors.textPrimary,
              fontSize: emphasized ? 16 : 13,
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

String _quantity(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toStringAsFixed(2);

String _shortTime(DateTime value) {
  final date = value.toLocal();
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:${date.minute.toString().padLeft(2, '0')} '
      '${date.hour >= 12 ? 'PM' : 'AM'}';
}

String _titleCase(String value) {
  return value
      .replaceAll('_', ' ')
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
