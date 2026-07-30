import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shop/domain/entities/shop_entity.dart';
import '../../domain/entities/sale_entity.dart';

/// Builds the monochrome A4 tax invoice used for printed sales records.
class SaleInvoicePdf {
  SaleInvoicePdf._();

  static const _ink = PdfColors.black;
  static const _border = pw.BorderSide(color: _ink, width: 0.8);

  static Future<Uint8List> build({
    required PdfPageFormat format,
    required SaleEntity sale,
    required ShopEntity shop,
  }) async {
    pw.ImageProvider? logo;
    final logoUrl = shop.logoUrl?.trim();
    if (logoUrl != null && logoUrl.isNotEmpty) {
      try {
        logo = await networkImage(logoUrl);
      } catch (_) {
        logo = null;
      }
    }

    final document = pw.Document(
      title: 'Tax Invoice ${_invoiceNumber(sale)}',
      author: shop.name,
      creator: 'Koshvio',
      subject: 'Tax invoice',
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 32),
        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),
        build: (_) => [
          _InvoiceHeader(shop: shop, logo: logo),
          pw.SizedBox(height: 10),
          _InvoiceMeta(sale: sale),
          pw.SizedBox(height: 18),
          if (sale.isVoided) ...[_VoidBanner(), pw.SizedBox(height: 12)],
          _ItemsTable(sale: sale),
          _Summary(sale: sale),
          _Signatures(),
        ],
      ),
    );

    return document.save();
  }
}

class _InvoiceHeader extends pw.StatelessWidget {
  _InvoiceHeader({required this.shop, required this.logo});

  final ShopEntity shop;
  final pw.ImageProvider? logo;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Column(
      children: [
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            _CompanyLogo(shop: shop, logo: logo),
            pw.SizedBox(width: 12),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    shop.name,
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                      decoration: pw.TextDecoration.underline,
                    ),
                  ),
                  if (shop.address.trim().isNotEmpty)
                    _headerLine(shop.address.trim()),
                  if (shop.phone.trim().isNotEmpty)
                    _headerLine('Ph.No: ${shop.phone.trim()}'),
                  if (shop.registrationNumber.trim().isNotEmpty)
                    _headerLine('Reg. No.: ${shop.registrationNumber.trim()}'),
                  if (shop.panVatNumber?.trim().isNotEmpty == true)
                    _headerLine('PAN / VAT No.: ${shop.panVatNumber!.trim()}'),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 7),
        pw.Container(height: 0.8, color: SaleInvoicePdf._ink),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 5),
          child: pw.Text(
            'Tax Invoice',
            style: pw.TextStyle(
              fontSize: 11,
              fontWeight: pw.FontWeight.bold,
              decoration: pw.TextDecoration.underline,
            ),
          ),
        ),
        pw.Container(height: 0.8, color: SaleInvoicePdf._ink),
      ],
    );
  }

  pw.Widget _headerLine(String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 4),
    child: pw.Text(
      value,
      style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
    ),
  );
}

class _CompanyLogo extends pw.StatelessWidget {
  _CompanyLogo({required this.shop, required this.logo});

  final ShopEntity shop;
  final pw.ImageProvider? logo;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: 74,
      height: 64,
      alignment: pw.Alignment.center,
      child: logo == null
          ? pw.Container(
              width: 58,
              height: 58,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: SaleInvoicePdf._ink, width: 0.8),
              ),
              child: pw.Text(
                _initials(shop.name),
                style: pw.TextStyle(
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            )
          : pw.Image(logo!, fit: pw.BoxFit.contain),
    );
  }
}

class _InvoiceMeta extends pw.StatelessWidget {
  _InvoiceMeta({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            children: [
              _meta('M/S', _customerName(sale)),
              _meta('Contact No', _optional(sale.customerPhone)),
            ],
          ),
        ),
        pw.SizedBox(width: 30),
        pw.Expanded(
          child: pw.Column(
            children: [
              _meta('Invoice No.', _invoiceNumber(sale)),
              _meta('Invoice Date', _date(sale.createdAt)),
              _meta('Payment Status', _titleCase(sale.paymentStatus)),
              _meta('Mode of Payment', _titleCase(sale.paymentMethod)),
            ],
          ),
        ),
      ],
    );
  }

  pw.Widget _meta(String label, String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(bottom: 8),
    child: pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 82,
          child: pw.Text(
            label,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Text(':', style: const pw.TextStyle(fontSize: 9)),
        pw.SizedBox(width: 7),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 9)),
        ),
      ],
    ),
  );
}

class _ItemsTable extends pw.StatelessWidget {
  _ItemsTable({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    final fillerRows = (10 - sale.items.length).clamp(0, 7);
    return pw.Table(
      border: pw.TableBorder.all(color: SaleInvoicePdf._ink, width: 0.8),
      columnWidths: const {
        0: pw.FlexColumnWidth(0.55),
        1: pw.FlexColumnWidth(1.05),
        2: pw.FlexColumnWidth(3.45),
        3: pw.FlexColumnWidth(1.05),
        4: pw.FlexColumnWidth(0.75),
        5: pw.FlexColumnWidth(1.25),
        6: pw.FlexColumnWidth(1.25),
        7: pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          children: [
            for (final label in const [
              'S.N.',
              'HS Code',
              'Description',
              'Quantity',
              'Unit',
              'Rate',
              'Discount',
              'Amount',
            ])
              _cell(label, header: true, height: 28),
          ],
        ),
        for (var index = 0; index < sale.items.length; index++)
          _itemRow(index, sale.items[index]),
        for (var index = 0; index < fillerRows; index++)
          pw.TableRow(
            children: [
              for (var column = 0; column < 8; column++) _cell('', height: 28),
            ],
          ),
      ],
    );
  }

  pw.TableRow _itemRow(int index, SaleItemEntity item) {
    return pw.TableRow(
      children: [
        _cell('${index + 1}', align: pw.TextAlign.center),
        _cell(item.sku.trim().isEmpty ? '-' : item.sku),
        _cell(item.productName),
        _cell(_quantity(item.quantity), align: pw.TextAlign.center),
        _cell('Pcs', align: pw.TextAlign.center),
        _cell(_amount(item.unitSellingPrice), align: pw.TextAlign.right),
        _cell(_amount(item.discount), align: pw.TextAlign.right),
        _cell(_amount(item.netSales), align: pw.TextAlign.right),
      ],
    );
  }
}

pw.Widget _cell(
  String value, {
  bool header = false,
  double height = 30,
  pw.TextAlign align = pw.TextAlign.left,
}) {
  return pw.Container(
    height: height,
    alignment: header ? pw.Alignment.center : pw.Alignment.centerLeft,
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
    child: pw.Text(
      value,
      textAlign: header ? pw.TextAlign.center : align,
      style: pw.TextStyle(
        fontSize: header ? 8 : 8.5,
        fontWeight: header ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

class _Summary extends pw.StatelessWidget {
  _Summary({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    final nonTaxable = sale.tax == 0 ? sale.netSales : 0.0;
    final taxable = sale.tax > 0 ? sale.netSales : 0.0;
    final hasDue = sale.balanceDue.abs() >= 0.005;
    final settlementHeight = (hasDue ? 5 : 4) * 27.3;
    final note = sale.note?.trim();
    return pw.Table(
      border: const pw.TableBorder(
        left: SaleInvoicePdf._border,
        right: SaleInvoicePdf._border,
        bottom: SaleInvoicePdf._border,
        horizontalInside: SaleInvoicePdf._border,
        verticalInside: SaleInvoicePdf._border,
      ),
      columnWidths: const {
        0: pw.FlexColumnWidth(4.55),
        1: pw.FlexColumnWidth(4.3),
        2: pw.FlexColumnWidth(1.5),
      },
      children: [
        pw.TableRow(
          children: [
            pw.Container(
              height: 82,
              padding: const pw.EdgeInsets.all(8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _bold('In Words:'),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    _amountInWords(sale.totalAmount),
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ],
              ),
            ),
            pw.Column(
              children: [
                _totalLabel('Gross Amount'),
                _totalLabel('Discount'),
                _totalLabel('Non Taxable Amount'),
              ],
            ),
            pw.Column(
              children: [
                _totalValue(sale.subtotal),
                _totalValue(sale.discount),
                _totalValue(nonTaxable),
              ],
            ),
          ],
        ),
        pw.TableRow(
          children: [
            pw.Container(
              height: settlementHeight,
              padding: const pw.EdgeInsets.all(8),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  _bold('Remarks:'),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    note == null || note.isEmpty
                        ? 'Goods once sold will not be taken back.'
                        : note,
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ],
              ),
            ),
            pw.Column(
              children: [
                _totalLabel('Taxable Amount'),
                _totalLabel(_taxLabel(sale)),
                _totalLabel('Net Amount', strong: true),
                _totalLabel('Paid Amount'),
                if (hasDue) _totalLabel('Due Amount', strong: true),
              ],
            ),
            pw.Column(
              children: [
                _totalValue(taxable),
                _totalValue(sale.tax),
                _totalValue(sale.totalAmount, strong: true),
                _totalValue(sale.paidAmount),
                if (hasDue) _totalValue(sale.balanceDue, strong: true),
              ],
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _bold(String text) => pw.Text(
    text,
    style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
  );

  pw.Widget _totalLabel(String text, {bool strong = false}) => pw.Container(
    height: 27.3,
    alignment: pw.Alignment.centerRight,
    padding: const pw.EdgeInsets.symmetric(horizontal: 7),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: SaleInvoicePdf._border),
    ),
    child: pw.Text(
      text,
      textAlign: pw.TextAlign.right,
      style: pw.TextStyle(fontSize: 8.5, fontWeight: pw.FontWeight.bold),
    ),
  );

  pw.Widget _totalValue(double value, {bool strong = false}) => pw.Container(
    height: 27.3,
    alignment: pw.Alignment.centerRight,
    padding: const pw.EdgeInsets.symmetric(horizontal: 7),
    decoration: const pw.BoxDecoration(
      border: pw.Border(bottom: SaleInvoicePdf._border),
    ),
    child: pw.Text(
      _amount(value),
      textAlign: pw.TextAlign.right,
      style: pw.TextStyle(
        fontSize: 8.5,
        fontWeight: strong ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

class _Signatures extends pw.StatelessWidget {
  @override
  pw.Widget build(pw.Context context) {
    return pw.Padding(
      padding: const pw.EdgeInsets.fromLTRB(26, 26, 26, 0),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          _signature('Entry By'),
          _signature('Received By'),
          _signature('Authorised Signature'),
        ],
      ),
    );
  }

  pw.Widget _signature(String label) => pw.SizedBox(
    width: 105,
    child: pw.Column(
      children: [
        pw.Container(height: 0.8, color: SaleInvoicePdf._ink),
        pw.SizedBox(height: 4),
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
        ),
      ],
    ),
  );
}

class _VoidBanner extends pw.StatelessWidget {
  @override
  pw.Widget build(pw.Context context) => pw.Container(
    width: double.infinity,
    padding: const pw.EdgeInsets.symmetric(vertical: 6),
    decoration: pw.BoxDecoration(border: pw.Border.all(width: 1.2)),
    child: pw.Text(
      'VOIDED INVOICE',
      textAlign: pw.TextAlign.center,
      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
    ),
  );
}

String _optional(String? value) {
  final trimmed = value?.trim();
  return trimmed == null || trimmed.isEmpty ? '-' : trimmed;
}

String _customerName(SaleEntity sale) {
  final name = sale.customerName?.trim();
  return name == null || name.isEmpty ? 'Walk-in Customer' : name;
}

String _invoiceNumber(SaleEntity sale) {
  final number = sale.saleNumber.trim();
  if (number.isNotEmpty) return number;
  final id = sale.id.trim();
  return id.isEmpty ? 'N/A' : id.toUpperCase();
}

String _initials(String value) {
  final parts = value
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'KS';
  if (parts.length == 1) {
    final word = parts.first;
    return word.substring(0, word.length > 1 ? 2 : 1).toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}

String _amount(double value) {
  final sign = value < 0 ? '-' : '';
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  final digits = parts.first;
  final grouped = <String>[];
  var end = digits.length;
  while (end > 3) {
    grouped.insert(0, digits.substring(end - 3, end));
    end -= 3;
  }
  grouped.insert(0, digits.substring(0, end));
  return '$sign${grouped.join(',')}.${parts.last}';
}

String _quantity(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value.toStringAsFixed(2);

String _date(DateTime value) {
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final local = value.toLocal();
  return '${local.day.toString().padLeft(2, '0')} ${months[local.month - 1]} ${local.year}';
}

String _titleCase(String value) => value
    .trim()
    .replaceAll('_', ' ')
    .split(RegExp(r'\s+'))
    .where((part) => part.isNotEmpty)
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join(' ');

String _amountInWords(double value) {
  final rupees = value.abs().floor();
  final paisa = ((value.abs() - rupees) * 100).round();
  final words = _numberInWords(rupees);
  final paisaWords = paisa == 0 ? '' : ' and ${_numberInWords(paisa)} Paisa';
  final prefix = value < 0 ? 'Minus ' : '';
  return '${prefix}Rupees $words$paisaWords Only';
}

String _taxLabel(SaleEntity sale) {
  if (sale.tax <= 0 || sale.netSales <= 0) return 'VAT';
  final rate = sale.tax / sale.netSales * 100;
  final formatted = rate == rate.roundToDouble()
      ? rate.toStringAsFixed(0)
      : rate.toStringAsFixed(2);
  return 'VAT $formatted%';
}

String _numberInWords(int value) {
  if (value == 0) return 'Zero';
  const ones = [
    '',
    'One',
    'Two',
    'Three',
    'Four',
    'Five',
    'Six',
    'Seven',
    'Eight',
    'Nine',
    'Ten',
    'Eleven',
    'Twelve',
    'Thirteen',
    'Fourteen',
    'Fifteen',
    'Sixteen',
    'Seventeen',
    'Eighteen',
    'Nineteen',
  ];
  const tens = [
    '',
    '',
    'Twenty',
    'Thirty',
    'Forty',
    'Fifty',
    'Sixty',
    'Seventy',
    'Eighty',
    'Ninety',
  ];

  String belowThousand(int number) {
    final words = <String>[];
    if (number >= 100) {
      words.add('${ones[number ~/ 100]} Hundred');
      number %= 100;
    }
    if (number >= 20) {
      words.add(tens[number ~/ 10]);
      number %= 10;
    }
    if (number > 0) words.add(ones[number]);
    return words.join(' ');
  }

  final words = <String>[];
  var remaining = value;
  for (final unit in const [
    (10000000, 'Crore'),
    (100000, 'Lakh'),
    (1000, 'Thousand'),
  ]) {
    if (remaining >= unit.$1) {
      words.add('${belowThousand(remaining ~/ unit.$1)} ${unit.$2}');
      remaining %= unit.$1;
    }
  }
  if (remaining > 0) words.add(belowThousand(remaining));
  return words.join(' ');
}
