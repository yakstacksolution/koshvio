import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shop/domain/entities/shop_entity.dart';
import '../../domain/entities/sale_entity.dart';

/// Builds a clean, professional A4 invoice with a banded layout in the app's
/// brand green: a header carrying the shop identity + contact details, a light
/// body with the parties, an itemised table, a right-aligned totals block and a
/// footer with the terms and a closing line.
class SaleInvoicePdf {
  SaleInvoicePdf._();

  // Palette — matched to the app theme (AppColors.primaryDark / primary).
  static const _band = PdfColor.fromInt(0xFF15803D); // primaryDark band color
  static const _ink = PdfColor.fromInt(0xFF1F2937);
  static const _muted = PdfColor.fromInt(0xFF6B7280);
  static const _line = PdfColor.fromInt(0xFFCBD5E1);
  static const _white = PdfColor.fromInt(0xFFFFFFFF);
  static const _whiteMuted = PdfColor.fromInt(0xFFCFEAD8); // soft green-tinted white
  static const _danger = PdfColor.fromInt(0xFFDC2626);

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
      title: 'Invoice ${sale.saleNumber}',
      author: shop.name,
      creator: 'Koshvio',
      subject: 'Sales invoice',
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),
        // Identical header and footer band on every page/slip.
        header: (context) => _Header(shop: shop, logo: logo),
        footer: (context) => _Footer(sale: sale),
        build: (context) => [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(40, 26, 40, 12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _TitleRow(sale: sale),
                pw.SizedBox(height: 20),
                _BillTo(sale: sale),
                pw.SizedBox(height: 20),
                if (sale.isVoided) ...[
                  _VoidBanner(),
                  pw.SizedBox(height: 14),
                ],
                _ItemsTable(items: sale.items),
                pw.SizedBox(height: 18),
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(child: _PaymentMeta(sale: sale)),
                    pw.SizedBox(width: 24),
                    _Totals(sale: sale),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return document.save();
  }
}

// ── Header band ──────────────────────────────────────────────────────────
class _Header extends pw.StatelessWidget {
  _Header({required this.shop, required this.logo});

  final ShopEntity shop;
  final pw.ImageProvider? logo;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: double.infinity,
      color: SaleInvoicePdf._band,
      padding: const pw.EdgeInsets.fromLTRB(40, 34, 40, 0),
      child: pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              _Logo(shop: shop, logo: logo),
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      shop.name,
                      style: pw.TextStyle(
                        color: SaleInvoicePdf._white,
                        fontSize: 22,
                        fontWeight: pw.FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                    ),
                    if (shop.category.trim().isNotEmpty) ...[
                      pw.SizedBox(height: 4),
                      pw.Text(
                        shop.category.trim().toUpperCase(),
                        style: pw.TextStyle(
                          color: SaleInvoicePdf._whiteMuted,
                          fontSize: 8,
                          letterSpacing: 2.2,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    for (final line in _contactLines(shop))
                      pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 3),
                        child: pw.Text(
                          line,
                          textAlign: pw.TextAlign.right,
                          style: pw.TextStyle(
                            color: SaleInvoicePdf._whiteMuted,
                            fontSize: 9.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 22),
          pw.Container(height: 1, color: SaleInvoicePdf._whiteMuted),
          pw.SizedBox(height: 18),
        ],
      ),
    );
  }
}

class _Logo extends pw.StatelessWidget {
  _Logo({required this.shop, required this.logo});

  final ShopEntity shop;
  final pw.ImageProvider? logo;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: 56,
      height: 56,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        shape: pw.BoxShape.circle,
        border: pw.Border.all(color: SaleInvoicePdf._whiteMuted, width: 1.2),
      ),
      child: logo == null
          ? pw.Text(
              _initials(shop.name),
              style: pw.TextStyle(
                color: SaleInvoicePdf._white,
                fontSize: 18,
                fontWeight: pw.FontWeight.bold,
              ),
            )
          : pw.ClipOval(child: pw.Image(logo!, fit: pw.BoxFit.cover)),
    );
  }
}

// ── Date / invoice-no / title ──────────────────────────────────────────────
class _TitleRow extends pw.StatelessWidget {
  _TitleRow({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Date: ${_date(sale.createdAt)}',
                style: pw.TextStyle(color: SaleInvoicePdf._ink, fontSize: 10),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'Payment: ${_titleCase(sale.paymentStatus)}',
                style: pw.TextStyle(
                  color: SaleInvoicePdf._ink,
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Text(
              'No: ${sale.saleNumber}',
              style: pw.TextStyle(
                color: SaleInvoicePdf._ink,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              'INVOICE',
              style: pw.TextStyle(
                color: SaleInvoicePdf._ink,
                fontSize: 30,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BillTo extends pw.StatelessWidget {
  _BillTo({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    final phone = sale.customerPhone?.trim();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          _customerName(sale),
          style: pw.TextStyle(
            color: SaleInvoicePdf._ink,
            fontSize: 11.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        if (phone != null && phone.isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(
            phone,
            style: pw.TextStyle(color: SaleInvoicePdf._muted, fontSize: 9.5),
          ),
        ],
      ],
    );
  }
}

// ── Items table ────────────────────────────────────────────────────────────
class _ItemsTable extends pw.StatelessWidget {
  _ItemsTable({required this.items});

  final List<SaleItemEntity> items;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Table(
      columnWidths: const {
        0: pw.FlexColumnWidth(3.2),
        1: pw.FlexColumnWidth(1.4),
        2: pw.FlexColumnWidth(1),
        3: pw.FlexColumnWidth(1.4),
      },
      children: [
        pw.TableRow(
          decoration: const pw.BoxDecoration(color: SaleInvoicePdf._band),
          children: [
            _HeadCell('Description'),
            _HeadCell('Unit Cost'),
            _HeadCell('Qty'),
            _HeadCell('Amount', alignRight: true),
          ],
        ),
        for (final item in items) _row(item),
      ],
    );
  }

  pw.TableRow _row(SaleItemEntity item) {
    final category = item.categoryName?.trim();
    return pw.TableRow(
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(color: SaleInvoicePdf._line, width: 0.8),
        ),
      ),
      children: [
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 14),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                item.productName,
                style: pw.TextStyle(color: SaleInvoicePdf._ink, fontSize: 10),
              ),
              if (category != null && category.isNotEmpty) ...[
                pw.SizedBox(height: 2),
                pw.Text(
                  category,
                  style: pw.TextStyle(
                    color: SaleInvoicePdf._muted,
                    fontSize: 7.5,
                  ),
                ),
              ],
            ],
          ),
        ),
        _BodyCell(_money(item.unitSellingPrice)),
        _BodyCell(_quantity(item.quantity)),
        _BodyCell(_money(item.netSales), alignRight: true, bold: true),
      ],
    );
  }
}

class _HeadCell extends pw.StatelessWidget {
  _HeadCell(this.text, {this.alignRight = false});

  final String text;
  final bool alignRight;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          color: SaleInvoicePdf._white,
          fontSize: 9.5,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }
}

class _BodyCell extends pw.StatelessWidget {
  _BodyCell(this.text, {this.alignRight = false, this.bold = false});

  final String text;
  final bool alignRight;
  final bool bold;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: pw.Text(
        text,
        textAlign: alignRight ? pw.TextAlign.right : pw.TextAlign.left,
        style: pw.TextStyle(
          color: SaleInvoicePdf._ink,
          fontSize: 10,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        ),
      ),
    );
  }
}

// ── Payment meta + totals ──────────────────────────────────────────────────
class _PaymentMeta extends pw.StatelessWidget {
  _PaymentMeta({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    final note = sale.note?.trim();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(
          'PAYMENT DETAILS',
          style: pw.TextStyle(
            color: SaleInvoicePdf._muted,
            fontSize: 8,
            letterSpacing: 1,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 6),
        _metaLine('Method', _titleCase(sale.paymentMethod)),
        _metaLine('Status', _titleCase(sale.paymentStatus)),
        _metaLine('Items', _quantity(sale.quantitySold)),
        if (note != null && note.isNotEmpty) ...[
          pw.SizedBox(height: 10),
          pw.Text(
            'Note',
            style: pw.TextStyle(
              color: SaleInvoicePdf._ink,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            note,
            style: pw.TextStyle(color: SaleInvoicePdf._muted, fontSize: 9),
          ),
        ],
      ],
    );
  }

  pw.Widget _metaLine(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 3),
      child: pw.Row(
        children: [
          pw.SizedBox(
            width: 60,
            child: pw.Text(
              label,
              style: pw.TextStyle(color: SaleInvoicePdf._muted, fontSize: 9),
            ),
          ),
          pw.Text(
            value,
            style: pw.TextStyle(
              color: SaleInvoicePdf._ink,
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _Totals extends pw.StatelessWidget {
  _Totals({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: 240,
      child: pw.Column(
        children: [
          _line('Sub Total', sale.subtotal),
          if (sale.discount > 0) _line('Discount', -sale.discount),
          if (sale.tax > 0) _line('Tax', sale.tax),
          _line('Less Deposit', sale.paidAmount),
          _divider(),
          _line(
            'Balance Due',
            sale.balanceDue,
            bold: true,
            color: sale.balanceDue > 0 ? SaleInvoicePdf._danger : SaleInvoicePdf._ink,
          ),
        ],
      ),
    );
  }

  pw.Widget _divider() => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 8),
        child: pw.Container(height: 0.8, color: SaleInvoicePdf._line),
      );

  pw.Widget _line(String label, double value, {bool bold = false, PdfColor? color}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            label,
            style: pw.TextStyle(
              color: bold ? SaleInvoicePdf._ink : SaleInvoicePdf._muted,
              fontSize: bold ? 11 : 10,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
          pw.Text(
            _money(value),
            style: pw.TextStyle(
              color: color ?? SaleInvoicePdf._ink,
              fontSize: bold ? 11 : 10,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Footer band ────────────────────────────────────────────────────────────
class _Footer extends pw.StatelessWidget {
  _Footer({required this.sale});

  final SaleEntity sale;

  @override
  pw.Widget build(pw.Context context) {
    final terms = sale.note?.trim();
    return pw.Container(
      width: double.infinity,
      color: SaleInvoicePdf._band,
      padding: const pw.EdgeInsets.fromLTRB(40, 20, 40, 20),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Expanded(
            child: pw.Text(
              (terms == null || terms.isEmpty)
                  ? 'All remaining amounts are due on the first of the following month, pending previous payment arrangements.'
                  : terms,
              style: pw.TextStyle(
                color: SaleInvoicePdf._whiteMuted,
                fontSize: 8.5,
                lineSpacing: 2,
              ),
            ),
          ),
          pw.SizedBox(width: 24),
          pw.Expanded(
            child: pw.Text(
              'Thank you for your business!',
              style: pw.TextStyle(color: SaleInvoicePdf._white, fontSize: 10.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _VoidBanner extends pw.StatelessWidget {
  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: pw.BoxDecoration(
        color: const PdfColor.fromInt(0xFFFEE2E2),
        borderRadius: pw.BorderRadius.circular(6),
      ),
      child: pw.Text(
        'VOIDED INVOICE',
        textAlign: pw.TextAlign.center,
        style: pw.TextStyle(
          color: SaleInvoicePdf._danger,
          fontSize: 10,
          fontWeight: pw.FontWeight.bold,
          letterSpacing: 1,
        ),
      ),
    );
  }
}

// ── Helpers ─────────────────────────────────────────────────────────────────
List<String> _contactLines(ShopEntity shop) {
  final lines = <String>[
    if (shop.phone.trim().isNotEmpty) 'Phone: ${shop.phone.trim()}',
    if (shop.address.trim().isNotEmpty) shop.address.trim(),
    if (shop.shopType.trim().isNotEmpty) 'Type: ${shop.shopType.trim()}',
    if (shop.registrationNumber.trim().isNotEmpty)
      'Reg No: ${shop.registrationNumber.trim()}',
  ];
  // Always give the header a contact area even when a field is missing.
  if (lines.isEmpty) lines.add('Contact details not available');
  return lines;
}

String _money(double value) {
  final sign = value < 0 ? '-' : '';
  return '$sign Rs. ${value.abs().toStringAsFixed(2)}';
}

String _quantity(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}

String _customerName(SaleEntity sale) {
  final name = sale.customerName?.trim();
  return name == null || name.isEmpty ? 'Walk-in customer' : name;
}

String _date(DateTime value) {
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  final month = local.month.toString().padLeft(2, '0');
  return '$day/$month/${local.year}';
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

String _initials(String value) {
  final parts = value
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .toList();
  if (parts.isEmpty) return 'K';
  if (parts.length == 1) {
    return parts.first
        .substring(0, parts.first.length > 1 ? 2 : 1)
        .toUpperCase();
  }
  return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
}
