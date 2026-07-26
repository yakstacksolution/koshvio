import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/widgets/confirm_action_dialog.dart';
import '../../../../core/widgets/koshvio_dialog.dart';
import '../../../../injection_container.dart';
import '../../../inventory/presentation/bloc/inventory_refresh_cubit.dart';
import '../../../shop/domain/entities/shop_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../domain/entities/sale_entity.dart';
import '../../domain/repositories/sales_repository.dart';
import '../bloc/sales_bloc.dart';
import '../services/sale_invoice_pdf.dart';

class SaleDetailPage extends StatefulWidget {
  const SaleDetailPage({super.key, required this.sale});

  final SaleEntity sale;

  @override
  State<SaleDetailPage> createState() => _SaleDetailPageState();
}

class _SaleDetailPageState extends State<SaleDetailPage> {
  bool _printing = false;

  ShopEntity? _resolveShop(ShopState state) {
    for (final shop in state.shops) {
      if (shop.id == widget.sale.shopId) return shop;
    }
    return state.activeShop;
  }

  Future<void> _printInvoice(ShopEntity? shop) async {
    if (shop == null) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Shop details are unavailable for this invoice',
      );
      return;
    }
    setState(() => _printing = true);
    try {
      final invoice = await SaleInvoicePdf.build(
        format: PdfPageFormat.a4,
        sale: widget.sale,
        shop: shop,
      );
      await Printing.layoutPdf(
        name: 'Invoice-${widget.sale.saleNumber}',
        onLayout: (_) async => invoice,
      );
    } on MissingPluginException catch (error, stackTrace) {
      debugPrint('Invoice printing plugin is unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        AppUtils.showSnackBar(
          context,
          MsgType.error,
          'Printing was just installed. Restart the app and try again.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Invoice printing failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        AppUtils.showSnackBar(
          context,
          MsgType.error,
          'Could not prepare this invoice. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _recordPayment() async {
    final recordedAmount = await showDialog<double>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _RecordPaymentDialog(sale: widget.sale),
    );
    if (recordedAmount != null && mounted) {
      final paidAmount = widget.sale.paidAmount + recordedAmount;
      final balanceDue = (widget.sale.totalAmount - paidAmount)
          .clamp(0, double.infinity)
          .toDouble();
      context.read<SalesBloc>().add(
        SalePaymentApplied(widget.sale.id, paidAmount, balanceDue),
      );
      AppUtils.showSnackBar(
        context,
        MsgType.success,
        'Payment recorded successfully',
      );
      Navigator.of(context).pop(true);
    }
  }

  Future<void> _voidSale() async {
    final confirmed = await showConfirmActionDialog(
      context,
      title: 'Void sale',
      message:
          'This restores all sold quantities using their original cost and excludes this sale from profit reports.',
      confirmLabel: 'Void Sale',
      action: () async {
        final result = await sl<SalesRepository>().voidSale(widget.sale.id);
        result.fold((failure) => throw Exception(failure.message), (_) {});
      },
    );
    if (!confirmed || !mounted) return;
    context.read<SalesBloc>().add(SaleVoidedApplied(widget.sale.id));
    sl<InventoryRefreshCubit>().productsChanged(widget.sale.shopId);
    AppUtils.showSnackBar(
      context,
      MsgType.success,
      'Sale voided and stock restored',
    );
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final sale = widget.sale;
    final textTheme = KoshvioTheme.getTextTheme(context);
    final shop = _resolveShop(context.watch<ShopBloc>().state);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Sale Details',
        actions: [
          IconButton(
            tooltip: 'Print invoice',
            onPressed: _printing ? null : () => _printInvoice(shop),
            icon: _printing
                ? const SizedBox(
                    width: 19,
                    height: 19,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.print_outlined),
          ),
        ],
      ),
      bottomNavigationBar: !sale.isVoided && sale.balanceDue > 0
          ? Container(
              decoration: const BoxDecoration(
                color: AppColors.card,
                border: Border(top: BorderSide(color: AppColors.border)),
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: FilledButton.icon(
                    onPressed: _recordPayment,
                    icon: const Icon(Icons.payments_outlined),
                    label: Text(
                      'Record Payment · ${sale.balanceDue.toStringAsFixed(2)} due',
                      style: textTheme.bodyTextMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: AppColors.primary,
                    ),
                  ),
                ),
              ),
            )
          : null,
      body: SafeArea(
        top: false,
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _BillingSheet(
              sale: sale,
              shop: shop,
              printing: _printing,
              onPrint: () => _printInvoice(shop),
            ),
            const SizedBox(height: 18),
            _InternalSaleSummary(sale: sale),
            if (!sale.isVoided) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(
                onPressed: _voidSale,
                icon: const Icon(Icons.cancel_outlined),
                label: Text(
                  'Void Sale & Restore Stock',
                  style: textTheme.bodyTextMedium?.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  minimumSize: const Size.fromHeight(50),
                  side: const BorderSide(color: AppColors.danger),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Owns the controller until the dialog route and its closing animation are
/// fully disposed.
class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({required this.sale});

  final SaleEntity sale;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  late final TextEditingController _amount;
  String _method = 'cash';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.sale.balanceDue.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final payment = double.tryParse(_amount.text.trim());
    if (payment == null ||
        !payment.isFinite ||
        payment <= 0 ||
        payment > widget.sale.balanceDue) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Enter an amount between 0 and ${widget.sale.balanceDue.toStringAsFixed(2)}',
      );
      return;
    }

    setState(() => _saving = true);
    final result = await sl<SalesRepository>().recordPayment(
      saleId: widget.sale.id,
      amount: payment,
      method: _method,
    );
    if (!mounted) return;
    result.fold((failure) {
      setState(() => _saving = false);
      AppUtils.showSnackBar(context, MsgType.error, failure.message);
    }, (_) => Navigator.of(context).pop(payment));
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: KoshvioDialog(
        title: 'Record Payment',
        icon: Icons.payments_outlined,
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save Payment'),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _amount,
              enabled: !_saving,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Amount',
                helperText:
                    'Balance: ${widget.sale.balanceDue.toStringAsFixed(2)}',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(
                labelText: 'Method',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'cash', child: Text('Cash')),
                DropdownMenuItem(value: 'card', child: Text('Card')),
                DropdownMenuItem(value: 'bank', child: Text('Bank transfer')),
                DropdownMenuItem(
                  value: 'digital',
                  child: Text('Digital wallet'),
                ),
              ],
              onChanged: _saving
                  ? null
                  : (value) => setState(() => _method = value ?? 'cash'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillingSheet extends StatelessWidget {
  const _BillingSheet({
    required this.sale,
    required this.shop,
    required this.printing,
    required this.onPrint,
  });

  final SaleEntity sale;
  final ShopEntity? shop;
  final bool printing;
  final VoidCallback onPrint;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final customer = sale.customerName?.trim();
    final phone = sale.customerPhone?.trim();
    final hasLogo = shop?.logoUrl?.trim().isNotEmpty == true;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(17),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    clipBehavior: Clip.antiAlias,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: hasLogo
                        ? Image.network(
                            shop!.logoUrl!,
                            fit: BoxFit.cover,
                            width: 48,
                            height: 48,
                            cacheWidth: 150,
                            errorBuilder: (_, _, _) =>
                                const _ShopLogoPlaceholder(),
                          )
                        : const _ShopLogoPlaceholder(),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shop?.name ?? 'Shop',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyTextLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (shop?.address.trim().isNotEmpty == true)
                          Text(
                            shop!.address,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMiniSubTitle?.copyWith(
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
                        'INVOICE',
                        style: textTheme.bodyTextLarge?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                      Text(
                        sale.saleNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMiniSubTitle?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(17),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _InvoiceInformation(
                      label: 'BILL TO',
                      title: customer == null || customer.isEmpty
                          ? 'Walk-in customer'
                          : customer,
                      subtitle: phone == null || phone.isEmpty
                          ? sale.paymentStatus == 'paid'
                                ? 'Payment completed'
                                : '${formatCurrency(sale.balanceDue)} due'
                          : phone,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _InvoiceInformation(
                      label: 'SALE DATE',
                      title: _dateTime(sale.createdAt),
                      subtitle: _titleCase(sale.paymentMethod),
                    ),
                  ),
                ],
              ),
            ),
            if (sale.isVoided)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(17, 0, 17, 14),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.cashOutLight,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  'VOIDED INVOICE',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyTextSmall?.copyWith(
                    color: AppColors.danger,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 9),
              color: const Color(0xFFF8FAFC),
              child: Row(
                children: [
                  Expanded(
                    child: Text('ITEM', style: _invoiceTableHeader(textTheme)),
                  ),
                  SizedBox(
                    width: 78,
                    child: Text(
                      'AMOUNT',
                      textAlign: TextAlign.end,
                      style: _invoiceTableHeader(textTheme),
                    ),
                  ),
                ],
              ),
            ),
            for (var index = 0; index < sale.items.length; index++) ...[
              _InvoiceItemRow(item: sale.items[index]),
              if (index != sale.items.length - 1)
                const Divider(height: 1, indent: 17, endIndent: 17),
            ],
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(17),
              child: Column(
                children: [
                  _InvoiceTotalRow(label: 'Subtotal', value: sale.subtotal),
                  if (sale.discount > 0)
                    _InvoiceTotalRow(label: 'Discount', value: -sale.discount),
                  if (sale.tax > 0)
                    _InvoiceTotalRow(label: 'Tax', value: sale.tax),
                  const Divider(height: 20),
                  _InvoiceTotalRow(
                    label: 'Total',
                    value: sale.totalAmount,
                    emphasized: true,
                  ),
                  _InvoiceTotalRow(label: 'Paid', value: sale.paidAmount),
                  _InvoiceTotalRow(
                    label: 'Balance due',
                    value: sale.balanceDue,
                    color: sale.balanceDue > 0
                        ? AppColors.warning
                        : AppColors.textPrimary,
                  ),
                ],
              ),
            ),
            if (sale.note?.trim().isNotEmpty == true) ...[
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(17),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.notes_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        sale.note!.trim(),
                        style: textTheme.bodyTextSmall?.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(17, 12, 17, 14),
              color: const Color(0xFFF8FAFC),
              child: OutlinedButton.icon(
                onPressed: printing ? null : onPrint,
                icon: printing
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.print_outlined, size: 18),
                label: Text(printing ? 'Preparing invoice…' : 'Print invoice'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextStyle? _invoiceTableHeader(dynamic textTheme) {
    return textTheme.bodyMiniSubTitle?.copyWith(
      color: AppColors.textSecondary,
      fontWeight: FontWeight.w700,
      letterSpacing: 0.6,
    );
  }
}

class _ShopLogoPlaceholder extends StatelessWidget {
  const _ShopLogoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.storefront_rounded,
      color: AppColors.primaryDark,
      size: 24,
    );
  }
}

class _InvoiceInformation extends StatelessWidget {
  const _InvoiceInformation({
    required this.label,
    required this.title,
    required this.subtitle,
  });

  final String label;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodyMiniSubTitle?.copyWith(
            color: AppColors.primaryDark,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyTextSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyMiniSubTitle?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _InvoiceItemRow extends StatelessWidget {
  const _InvoiceItemRow({required this.item});

  final SaleItemEntity item;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.productName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyTextSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_quantity(item.quantity)} × '
                  '${formatCurrency(item.unitSellingPrice)} · ${item.sku}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMiniSubTitle?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 78,
            child: Text(
              formatCurrency(item.netSales),
              textAlign: TextAlign.end,
              style: textTheme.bodyTextSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InvoiceTotalRow extends StatelessWidget {
  const _InvoiceTotalRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.color,
  });

  final String label;
  final double value;
  final bool emphasized;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final prefix = value < 0 ? '-' : '';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: textTheme.bodyTextSmall?.copyWith(
                color: emphasized
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
                fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
          Text(
            '$prefix${formatCurrency(value)}',
            style:
                (emphasized ? textTheme.bodyTextLarge : textTheme.bodyTextSmall)
                    ?.copyWith(
                      color: color ?? AppColors.textPrimary,
                      fontWeight: emphasized
                          ? FontWeight.w800
                          : FontWeight.w700,
                    ),
          ),
        ],
      ),
    );
  }
}

class _InternalSaleSummary extends StatelessWidget {
  const _InternalSaleSummary({required this.sale});

  final SaleEntity sale;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final positive = sale.grossProfit >= 0;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.lock_outline_rounded,
                size: 17,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 7),
              Text(
                'Internal business summary',
                style: textTheme.bodyTextSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Text(
                'NOT PRINTED',
                style: textTheme.bodyMiniSubTitle?.copyWith(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _InternalMetric(
                  label: 'Net sales',
                  value: formatCurrency(sale.netSales),
                ),
              ),
              const _InternalDivider(),
              Expanded(
                child: _InternalMetric(
                  label: 'COGS',
                  value: formatCurrency(sale.costOfGoodsSold),
                ),
              ),
              const _InternalDivider(),
              Expanded(
                child: _InternalMetric(
                  label: positive ? 'Profit' : 'Loss',
                  value: formatCurrency(sale.grossProfit),
                  color: positive ? AppColors.primaryDark : AppColors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _InternalMetric extends StatelessWidget {
  const _InternalMetric({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodyMiniSubTitle?.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyTextSmall?.copyWith(
            color: color ?? AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _InternalDivider extends StatelessWidget {
  const _InternalDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.border,
    );
  }
}

String _quantity(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}

String _dateTime(DateTime value) {
  final local = value.toLocal();
  final hour = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour >= 12 ? 'PM' : 'AM';
  return '${local.year}-${local.month.toString().padLeft(2, '0')}-'
      '${local.day.toString().padLeft(2, '0')} · $hour:$minute $suffix';
}

String _titleCase(String value) {
  return value
      .trim()
      .replaceAll('_', ' ')
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
