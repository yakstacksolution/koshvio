import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../shop/domain/entities/shop_entity.dart';
import '../../domain/report_analytics.dart';

/// Builds a formal monochrome A4 business report matching the tax invoice.
class ReportPdf {
  ReportPdf._();

  static const _band = PdfColors.black;
  static const _ink = PdfColors.black;
  static const _muted = PdfColor.fromInt(0xFF404040);
  static const _line = PdfColors.black;
  static const _soft = PdfColor.fromInt(0xFFD9D9D9);
  static const _white = PdfColor.fromInt(0xFFFFFFFF);
  static const _blue = PdfColors.black;
  static const _violet = PdfColors.black;
  static const _amber = PdfColors.black;
  static const _danger = PdfColors.black;

  static Future<Uint8List> build({
    required PdfPageFormat format,
    required ShopEntity shop,
    required ReportAnalytics analytics,
    required String periodLabel,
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
      title: '${shop.name} performance report',
      author: shop.name,
      creator: 'Koshvio',
      subject: 'Business performance report',
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: format,
        margin: const pw.EdgeInsets.fromLTRB(40, 30, 40, 28),
        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),
        header: (context) =>
            _Header(shop: shop, logo: logo, periodLabel: periodLabel),
        footer: (context) => _Footer(analytics: analytics, context: context),
        build: (context) => [
          pw.Padding(
            padding: const pw.EdgeInsets.fromLTRB(0, 18, 0, 12),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _KpiRow(analytics: analytics),
                pw.SizedBox(height: 22),
                _SectionTitle('Profit & loss statement'),
                pw.SizedBox(height: 8),
                _StatementTable(analytics: analytics),
                pw.SizedBox(height: 22),
                _SectionTitle('Inventory position'),
                pw.SizedBox(height: 8),
                _InventoryTable(analytics: analytics),
                pw.SizedBox(height: 22),
                _SectionTitle('Top-performing products'),
                pw.SizedBox(height: 8),
                _ProductTable(analytics: analytics),
                pw.SizedBox(height: 22),
                _SectionTitle('Category breakdown'),
                pw.SizedBox(height: 8),
                _CategoryTable(analytics: analytics),
                if (analytics.paymentMethods.isNotEmpty) ...[
                  pw.SizedBox(height: 22),
                  _SectionTitle('Payment mix'),
                  pw.SizedBox(height: 8),
                  _PaymentTable(analytics: analytics),
                ],
              ],
            ),
          ),
        ],
      ),
    );

    return document.save();
  }
}

class _Header extends pw.StatelessWidget {
  _Header({required this.shop, required this.logo, required this.periodLabel});

  final ShopEntity shop;
  final pw.ImageProvider? logo;
  final String periodLabel;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: double.infinity,
      color: ReportPdf._white,
      padding: const pw.EdgeInsets.only(bottom: 7),
      child: pw.Column(
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              _Logo(shop: shop, logo: logo),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      shop.name,
                      style: pw.TextStyle(
                        color: ReportPdf._ink,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                        decoration: pw.TextDecoration.underline,
                      ),
                    ),
                    if (shop.address.trim().isNotEmpty)
                      _companyLine(shop.address.trim()),
                    if (shop.phone.trim().isNotEmpty)
                      _companyLine('Ph.No: ${shop.phone.trim()}'),
                    if (shop.registrationNumber.trim().isNotEmpty)
                      _companyLine(
                        'Reg. No.: ${shop.registrationNumber.trim()}',
                      ),
                    if (shop.panVatNumber?.trim().isNotEmpty == true)
                      _companyLine(
                        'PAN / VAT No.: ${shop.panVatNumber!.trim()}',
                      ),
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'REPORTING PERIOD',
                    style: pw.TextStyle(
                      fontSize: 8,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    periodLabel,
                    textAlign: pw.TextAlign.right,
                    style: const pw.TextStyle(fontSize: 9),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 7),
          pw.Container(height: 0.8, color: ReportPdf._ink),
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 5),
            child: pw.Text(
              'BUSINESS PERFORMANCE REPORT',
              style: pw.TextStyle(
                color: ReportPdf._ink,
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                decoration: pw.TextDecoration.underline,
              ),
            ),
          ),
          pw.Container(height: 0.8, color: ReportPdf._ink),
        ],
      ),
    );
  }

  pw.Widget _companyLine(String value) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 3),
    child: pw.Text(
      value,
      style: pw.TextStyle(
        color: ReportPdf._ink,
        fontSize: 8.5,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
}

class _Logo extends pw.StatelessWidget {
  _Logo({required this.shop, required this.logo});

  final ShopEntity shop;
  final pw.ImageProvider? logo;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: 72,
      height: 62,
      alignment: pw.Alignment.center,
      child: logo == null
          ? pw.Container(
              width: 56,
              height: 56,
              alignment: pw.Alignment.center,
              decoration: pw.BoxDecoration(
                border: pw.Border.all(color: ReportPdf._ink, width: 0.8),
              ),
              child: pw.Text(
                _initials(shop.name),
                style: pw.TextStyle(
                  color: ReportPdf._ink,
                  fontSize: 17,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            )
          : pw.Image(logo!, fit: pw.BoxFit.contain),
    );
  }
}

// ── KPI tiles ──────────────────────────────────────────────────────────────
class _KpiRow extends pw.StatelessWidget {
  _KpiRow({required this.analytics});

  final ReportAnalytics analytics;

  @override
  pw.Widget build(pw.Context context) {
    final tiles = <pw.Widget>[
      _KpiTile(
        label: 'Net sales',
        value: _money(analytics.netSales),
        accent: ReportPdf._band,
      ),
      _KpiTile(
        label: 'Gross profit',
        value: _money(analytics.grossProfit),
        accent: ReportPdf._blue,
      ),
      _KpiTile(
        label: 'Gross margin',
        value: '${analytics.grossMargin.toStringAsFixed(1)}%',
        accent: ReportPdf._violet,
      ),
      _KpiTile(
        label: 'Orders',
        value: '${analytics.orders}',
        accent: ReportPdf._amber,
      ),
    ];
    return pw.Row(
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) pw.SizedBox(width: 10),
          pw.Expanded(child: tiles[i]),
        ],
      ],
    );
  }
}

class _KpiTile extends pw.StatelessWidget {
  _KpiTile({required this.label, required this.value, required this.accent});

  final String label;
  final String value;
  final PdfColor accent;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        color: ReportPdf._white,
        border: pw.Border.all(color: ReportPdf._line, width: 0.7),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Container(width: 22, height: 3, color: accent),
          pw.SizedBox(height: 8),
          pw.Text(
            value,
            maxLines: 1,
            style: pw.TextStyle(
              color: ReportPdf._ink,
              fontSize: 13,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            label,
            style: pw.TextStyle(color: ReportPdf._muted, fontSize: 8),
          ),
        ],
      ),
    );
  }
}

// ── Section title ────────────────────────────────────────────────────────
class _SectionTitle extends pw.StatelessWidget {
  _SectionTitle(this.title);

  final String title;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Row(
      children: [
        pw.Text(
          title,
          style: pw.TextStyle(
            color: ReportPdf._ink,
            fontSize: 12.5,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    );
  }
}

// ── Profit & loss statement ────────────────────────────────────────────────
class _StatementTable extends pw.StatelessWidget {
  _StatementTable({required this.analytics});

  final ReportAnalytics analytics;

  @override
  pw.Widget build(pw.Context context) {
    return _Card(
      child: pw.Column(
        children: [
          _row('Net sales', _money(analytics.netSales)),
          _row('Cost of goods sold', _money(analytics.costOfGoodsSold)),
          _divider(),
          _row(
            'Gross profit',
            _money(analytics.grossProfit),
            emphasized: true,
            color: analytics.grossProfit >= 0
                ? ReportPdf._band
                : ReportPdf._danger,
          ),
          _row('Gross margin', '${analytics.grossMargin.toStringAsFixed(1)}%'),
          _divider(),
          _row('Discounts', _money(analytics.discount)),
          _row('Tax charged', _money(analytics.tax)),
          _row('Total billed', _money(analytics.totalBilled)),
          _row('Amount collected', _money(analytics.collected)),
          _row(
            'Outstanding',
            _money(analytics.outstanding),
            color: analytics.outstanding > 0 ? ReportPdf._amber : null,
          ),
          _row(
            'Collection rate',
            '${analytics.collectionRate.toStringAsFixed(1)}%',
          ),
        ],
      ),
    );
  }
}

// ── Inventory position ──────────────────────────────────────────────────────
class _InventoryTable extends pw.StatelessWidget {
  _InventoryTable({required this.analytics});

  final ReportAnalytics analytics;

  @override
  pw.Widget build(pw.Context context) {
    return _Card(
      child: pw.Column(
        children: [
          _row('Active products', '${analytics.activeProducts}'),
          _row('Inventory cost value', _money(analytics.inventoryValue)),
          _row('Potential retail value', _money(analytics.retailStockValue)),
          _row(
            'Potential stock margin',
            _money(analytics.potentialStockMargin),
            emphasized: true,
          ),
          _divider(),
          _row(
            'Low-stock products',
            '${analytics.lowStockProducts}',
            color: ReportPdf._amber,
          ),
          _row(
            'Out-of-stock products',
            '${analytics.outOfStockProducts}',
            color: ReportPdf._danger,
          ),
        ],
      ),
    );
  }
}

// ── Top products ─────────────────────────────────────────────────────────
class _ProductTable extends pw.StatelessWidget {
  _ProductTable({required this.analytics});

  final ReportAnalytics analytics;

  @override
  pw.Widget build(pw.Context context) {
    if (analytics.topProducts.isEmpty) {
      return _Empty('No product sales in this period');
    }
    return _Card(
      padding: pw.EdgeInsets.zero,
      child: pw.Table(
        columnWidths: const {
          0: pw.FixedColumnWidth(26),
          1: pw.FlexColumnWidth(3),
          2: pw.FlexColumnWidth(1.1),
          3: pw.FlexColumnWidth(1.6),
          4: pw.FlexColumnWidth(1.6),
        },
        children: [
          _headRow(const ['#', 'Product', 'Qty', 'Revenue', 'Profit']),
          for (var i = 0; i < analytics.topProducts.length; i++)
            _bodyRow([
              '${i + 1}',
              analytics.topProducts[i].name,
              _quantity(analytics.topProducts[i].quantity),
              _money(analytics.topProducts[i].sales),
              _money(analytics.topProducts[i].profit),
            ], last: i == analytics.topProducts.length - 1),
        ],
      ),
    );
  }
}

// ── Category breakdown ──────────────────────────────────────────────────────
class _CategoryTable extends pw.StatelessWidget {
  _CategoryTable({required this.analytics});

  final ReportAnalytics analytics;

  @override
  pw.Widget build(pw.Context context) {
    if (analytics.categories.isEmpty) {
      return _Empty('No category sales in this period');
    }
    return _Card(
      padding: pw.EdgeInsets.zero,
      child: pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(3),
          1: pw.FlexColumnWidth(1.2),
          2: pw.FlexColumnWidth(1.6),
          3: pw.FlexColumnWidth(1.6),
        },
        children: [
          _headRow(const ['Category', 'Qty', 'Revenue', 'Profit']),
          for (var i = 0; i < analytics.categories.length; i++)
            _bodyRow([
              analytics.categories[i].name,
              _quantity(analytics.categories[i].quantity),
              _money(analytics.categories[i].sales),
              _money(analytics.categories[i].profit),
            ], last: i == analytics.categories.length - 1),
        ],
      ),
    );
  }
}

// ── Payment mix ──────────────────────────────────────────────────────────
class _PaymentTable extends pw.StatelessWidget {
  _PaymentTable({required this.analytics});

  final ReportAnalytics analytics;

  @override
  pw.Widget build(pw.Context context) {
    return _Card(
      padding: pw.EdgeInsets.zero,
      child: pw.Table(
        columnWidths: const {
          0: pw.FlexColumnWidth(3),
          1: pw.FlexColumnWidth(1.2),
          2: pw.FlexColumnWidth(1.8),
        },
        children: [
          _headRow(const ['Method', 'Orders', 'Collected']),
          for (var i = 0; i < analytics.paymentMethods.length; i++)
            _bodyRow([
              analytics.paymentMethods[i].method,
              '${analytics.paymentMethods[i].orders}',
              _money(analytics.paymentMethods[i].amount),
            ], last: i == analytics.paymentMethods.length - 1),
        ],
      ),
    );
  }
}

// ── Footer band ────────────────────────────────────────────────────────────
class _Footer extends pw.StatelessWidget {
  _Footer({required this.analytics, required this.context});

  final ReportAnalytics analytics;
  final pw.Context context;

  @override
  pw.Widget build(pw.Context context) {
    final date = analytics.generatedAt;
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.only(top: 9),
      decoration: const pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: ReportPdf._line)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'Generated ${_date(date)} at $hour:$minute $period - Koshvio',
            style: pw.TextStyle(color: ReportPdf._muted, fontSize: 8),
          ),
          pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: pw.TextStyle(color: ReportPdf._muted, fontSize: 8),
          ),
        ],
      ),
    );
  }
}

// ── Shared building blocks ────────────────────────────────────────────────
class _Card extends pw.StatelessWidget {
  _Card({required this.child, this.padding = const pw.EdgeInsets.all(14)});

  final pw.Widget child;
  final pw.EdgeInsets padding;

  @override
  pw.Widget build(pw.Context context) {
    return pw.Container(
      width: double.infinity,
      padding: padding,
      decoration: pw.BoxDecoration(
        color: ReportPdf._white,
        border: pw.Border.all(color: ReportPdf._line, width: 0.7),
      ),
      child: child,
    );
  }
}

class _Empty extends pw.StatelessWidget {
  _Empty(this.message);

  final String message;

  @override
  pw.Widget build(pw.Context context) {
    return _Card(
      child: pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 14),
        child: pw.Center(
          child: pw.Text(
            message,
            style: pw.TextStyle(color: ReportPdf._muted, fontSize: 9.5),
          ),
        ),
      ),
    );
  }
}

pw.Widget _divider() => pw.Padding(
  padding: const pw.EdgeInsets.symmetric(vertical: 6),
  child: pw.Container(height: 0.8, color: ReportPdf._line),
);

pw.Widget _row(
  String label,
  String value, {
  bool emphasized = false,
  PdfColor? color,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 4),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(
            color: emphasized ? ReportPdf._ink : ReportPdf._muted,
            fontSize: emphasized ? 10.5 : 10,
            fontWeight: emphasized ? pw.FontWeight.bold : pw.FontWeight.normal,
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            color: color ?? ReportPdf._ink,
            fontSize: emphasized ? 10.5 : 10,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}

pw.TableRow _headRow(List<String> cells) {
  return pw.TableRow(
    decoration: const pw.BoxDecoration(color: ReportPdf._soft),
    children: [
      for (var i = 0; i < cells.length; i++)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: pw.Text(
            cells[i],
            textAlign: i >= 2 ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(
              color: ReportPdf._ink,
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
        ),
    ],
  );
}

pw.TableRow _bodyRow(List<String> cells, {required bool last}) {
  return pw.TableRow(
    decoration: pw.BoxDecoration(
      color: ReportPdf._white,
      border: last
          ? null
          : const pw.Border(
              bottom: pw.BorderSide(color: ReportPdf._soft, width: 0.8),
            ),
    ),
    children: [
      for (var i = 0; i < cells.length; i++)
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          child: pw.Text(
            cells[i],
            maxLines: 1,
            textAlign: i >= 2 ? pw.TextAlign.right : pw.TextAlign.left,
            style: pw.TextStyle(
              color: ReportPdf._ink,
              fontSize: 9,
              fontWeight: i == 0 || i >= 3
                  ? pw.FontWeight.bold
                  : pw.FontWeight.normal,
            ),
          ),
        ),
    ],
  );
}

// ── Helpers ─────────────────────────────────────────────────────────────────
final RegExp _grouping = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');

String _money(double value) {
  final sign = value < 0 ? '-' : '';
  final grouped = value.abs().round().toString().replaceAllMapped(
    _grouping,
    (m) => '${m[1]},',
  );
  return '${sign}Rs. $grouped';
}

String _quantity(double value) {
  return value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);
}

const _monthsShort = [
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

String _date(DateTime value) {
  final local = value.toLocal();
  final day = local.day.toString().padLeft(2, '0');
  return '$day ${_monthsShort[local.month - 1]} ${local.year}';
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
