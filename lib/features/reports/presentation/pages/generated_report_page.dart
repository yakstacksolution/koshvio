import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../shop/domain/entities/shop_entity.dart';
import '../../domain/report_analytics.dart';
import '../services/report_pdf.dart';

class GeneratedReportPage extends StatefulWidget {
  const GeneratedReportPage({
    super.key,
    required this.shop,
    required this.analytics,
    this.periodLabel = 'Selected period',
  });

  final ShopEntity shop;
  final ReportAnalytics analytics;
  final String periodLabel;

  @override
  State<GeneratedReportPage> createState() => _GeneratedReportPageState();
}

class _GeneratedReportPageState extends State<GeneratedReportPage> {
  ShopEntity get shop => widget.shop;
  ReportAnalytics get analytics => widget.analytics;

  bool _busy = false;

  String get _fileName {
    final safeShop = shop.name
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final safePeriod = widget.periodLabel.replaceAll(
      RegExp(r'[^A-Za-z0-9]+'),
      '-',
    );
    return 'Report-${safeShop.isEmpty ? 'shop' : safeShop}-$safePeriod';
  }

  Future<Uint8List> _buildPdf() => ReportPdf.build(
    format: PdfPageFormat.a4,
    shop: shop,
    analytics: analytics,
    periodLabel: widget.periodLabel,
  );

  Future<void> _run(Future<void> Function(Uint8List pdf) action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final pdf = await _buildPdf();
      await action(pdf);
    } on MissingPluginException catch (error, stackTrace) {
      debugPrint('Report PDF plugin unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        AppUtils.showSnackBar(
          context,
          MsgType.error,
          'PDF support was just installed. Restart the app and try again.',
        );
      }
    } catch (error, stackTrace) {
      debugPrint('Report PDF failed: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        AppUtils.showSnackBar(
          context,
          MsgType.error,
          'Could not prepare the report. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _download() =>
      _run((pdf) => Printing.sharePdf(bytes: pdf, filename: '$_fileName.pdf'));

  Future<void> _print() => _run(
    (pdf) => Printing.layoutPdf(name: _fileName, onLayout: (_) async => pdf),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Business Report',
        actions: [
          IconButton(
            tooltip: 'Print report',
            onPressed: _busy ? null : _print,
            icon: const Icon(Icons.print_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _busy
                ? const Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.4),
                    ),
                  )
                : IconButton(
                    tooltip: 'Download / share PDF',
                    onPressed: _download,
                    icon: const Icon(Icons.download_rounded),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _ReportHeader(
              shop: shop,
              analytics: analytics,
              periodLabel: widget.periodLabel,
            ),
            const SizedBox(height: 16),
            _ExecutiveGrid(analytics: analytics),
            const SizedBox(height: 22),
            const _ReportSectionTitle(
              title: 'Profit & loss statement',
              subtitle: 'Financial performance for this reporting period',
            ),
            const SizedBox(height: 10),
            _StatementCard(analytics: analytics),
            const SizedBox(height: 22),
            const _ReportSectionTitle(
              title: 'Inventory position',
              subtitle: 'Current inventory valuation and availability',
            ),
            const SizedBox(height: 10),
            _InventoryReport(analytics: analytics),
            const SizedBox(height: 22),
            const _ReportSectionTitle(
              title: 'Top-performing products',
              subtitle: 'Ranked by net sales contribution',
            ),
            const SizedBox(height: 10),
            _ProductReport(analytics: analytics),
            const SizedBox(height: 22),
            const _ReportSectionTitle(
              title: 'Category breakdown',
              subtitle: 'Sales and profit by product category',
            ),
            const SizedBox(height: 10),
            _CategoryReport(analytics: analytics),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _print,
                    icon: const Icon(Icons.print_outlined, size: 18),
                    label: const Text('Print'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : _download,
                    icon: _busy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.download_rounded, size: 18),
                    label: Text(_busy ? 'Preparing' : 'Export PDF'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _GeneratedFooter(analytics: analytics),
          ],
        ),
      ),
    );
  }
}

class _ReportHeader extends StatelessWidget {
  const _ReportHeader({
    required this.shop,
    required this.analytics,
    required this.periodLabel,
  });

  final ShopEntity shop;
  final ReportAnalytics analytics;
  final String periodLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final hasLogo = shop.logoUrl != null && shop.logoUrl!.trim().isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.textPrimary),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 58,
                height: 58,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: AppColors.border),
                ),
                child: hasLogo
                    ? Image.network(
                        shop.logoUrl!,
                        fit: BoxFit.contain,
                        cacheWidth: 160,
                        errorBuilder: (_, _, _) => const _LogoPlaceholder(),
                      )
                    : const _LogoPlaceholder(),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shop.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextLarge?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (shop.address.trim().isNotEmpty)
                      _CompanyLine(text: shop.address.trim()),
                    if (shop.phone.trim().isNotEmpty)
                      _CompanyLine(text: 'Ph.No: ${shop.phone.trim()}'),
                    if (shop.registrationNumber.trim().isNotEmpty)
                      _CompanyLine(
                        text: 'Reg. No.: ${shop.registrationNumber.trim()}',
                      ),
                    if (shop.panVatNumber?.trim().isNotEmpty == true)
                      _CompanyLine(
                        text: 'PAN / VAT No.: ${shop.panVatNumber!.trim()}',
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(height: 1, color: AppColors.textPrimary),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'BUSINESS PERFORMANCE REPORT',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
          Container(height: 1, color: AppColors.textPrimary),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.date_range_outlined,
                size: 16,
                color: AppColors.textSecondary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      periodLabel,
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${formatShortDate(analytics.range.start)} - '
                      '${formatShortDate(analytics.range.endExclusive.subtract(const Duration(days: 1)))}',
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'Generated ${formatShortDate(analytics.generatedAt)}',
                style: textTheme.bodyMiniSubTitle?.copyWith(
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompanyLine extends StatelessWidget {
  const _CompanyLine({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: KoshvioTheme.getTextTheme(context).bodyMiniSubTitle?.copyWith(
        color: AppColors.textSecondary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}

class _LogoPlaceholder extends StatelessWidget {
  const _LogoPlaceholder();

  @override
  Widget build(BuildContext context) {
    return const Icon(
      Icons.storefront_rounded,
      color: AppColors.textPrimary,
      size: 24,
    );
  }
}

class _ExecutiveGrid extends StatelessWidget {
  const _ExecutiveGrid({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: width,
              child: _ExecutiveMetric(
                label: 'Net sales',
                value: formatCurrency(analytics.netSales),
              ),
            ),
            SizedBox(
              width: width,
              child: _ExecutiveMetric(
                label: 'Gross profit',
                value: formatCurrency(analytics.grossProfit),
              ),
            ),
            SizedBox(
              width: width,
              child: _ExecutiveMetric(
                label: 'Gross margin',
                value: '${analytics.grossMargin.toStringAsFixed(1)}%',
              ),
            ),
            SizedBox(
              width: width,
              child: _ExecutiveMetric(
                label: 'Orders',
                value: '${analytics.orders}',
              ),
            ),
          ],
        );
      },
    );
  }
}

class _ExecutiveMetric extends StatelessWidget {
  const _ExecutiveMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: textTheme.bodyMiniSubTitle?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyTextMedium?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSectionTitle extends StatelessWidget {
  const _ReportSectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.headingSubTitle?.copyWith(
            fontWeight: FontWeight.w800,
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
    );
  }
}

class _StatementCard extends StatelessWidget {
  const _StatementCard({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    return _ReportCard(
      child: Column(
        children: [
          _ReportRow(label: 'Net sales', value: analytics.netSales),
          _ReportRow(
            label: 'Cost of goods sold',
            value: analytics.costOfGoodsSold,
          ),
          const Divider(height: 20),
          _ReportRow(
            label: 'Gross profit',
            value: analytics.grossProfit,
            emphasized: true,
            color: analytics.grossProfit >= 0
                ? AppColors.primaryDark
                : AppColors.danger,
          ),
          _TextReportRow(
            label: 'Gross margin',
            value: '${analytics.grossMargin.toStringAsFixed(1)}%',
          ),
          const Divider(height: 20),
          _ReportRow(label: 'Discounts', value: analytics.discount),
          _ReportRow(label: 'Tax charged', value: analytics.tax),
          _ReportRow(label: 'Total billed', value: analytics.totalBilled),
          _ReportRow(label: 'Amount collected', value: analytics.collected),
          _ReportRow(
            label: 'Outstanding',
            value: analytics.outstanding,
            color: analytics.outstanding > 0
                ? AppColors.warning
                : AppColors.textPrimary,
          ),
          _TextReportRow(
            label: 'Collection rate',
            value: '${analytics.collectionRate.toStringAsFixed(1)}%',
          ),
        ],
      ),
    );
  }
}

class _InventoryReport extends StatelessWidget {
  const _InventoryReport({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    return _ReportCard(
      child: Column(
        children: [
          _TextReportRow(
            label: 'Active products',
            value: '${analytics.activeProducts}',
          ),
          _ReportRow(
            label: 'Inventory cost value',
            value: analytics.inventoryValue,
          ),
          _ReportRow(
            label: 'Potential retail value',
            value: analytics.retailStockValue,
          ),
          _ReportRow(
            label: 'Potential stock margin',
            value: analytics.potentialStockMargin,
            emphasized: true,
          ),
          const Divider(height: 20),
          _TextReportRow(
            label: 'Low-stock products',
            value: '${analytics.lowStockProducts}',
            color: AppColors.warning,
          ),
          _TextReportRow(
            label: 'Out-of-stock products',
            value: '${analytics.outOfStockProducts}',
            color: AppColors.danger,
          ),
        ],
      ),
    );
  }
}

class _ProductReport extends StatelessWidget {
  const _ProductReport({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    if (analytics.topProducts.isEmpty) {
      return const _ReportEmpty(message: 'No product sales in this period');
    }
    return _ReportCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (
            var index = 0;
            index < analytics.topProducts.length;
            index++
          ) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: index == 0
                          ? AppColors.primaryLight
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: index == 0
                            ? AppColors.primaryDark
                            : AppColors.textSecondary,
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
                          analytics.topProducts[index].name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyTextSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${_quantity(analytics.topProducts[index].quantity)} sold',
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
                        formatCurrency(analytics.topProducts[index].sales),
                        style: textTheme.bodyTextSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        '${formatCurrency(analytics.topProducts[index].profit)} profit',
                        style: textTheme.bodyMiniSubTitle?.copyWith(
                          color: AppColors.primaryDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (index != analytics.topProducts.length - 1)
              const Divider(height: 1, indent: 52, endIndent: 14),
          ],
        ],
      ),
    );
  }
}

class _CategoryReport extends StatelessWidget {
  const _CategoryReport({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    if (analytics.categories.isEmpty) {
      return const _ReportEmpty(message: 'No category sales in this period');
    }
    return _ReportCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var index = 0; index < analytics.categories.length; index++) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      analytics.categories[index].name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodyTextSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    formatCurrency(analytics.categories[index].sales),
                    style: textTheme.bodyTextSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 70,
                    child: Text(
                      formatCurrency(analytics.categories[index].profit),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (index != analytics.categories.length - 1)
              const Divider(height: 1, indent: 14, endIndent: 14),
          ],
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.child,
    this.padding = const EdgeInsets.all(15),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: child,
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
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
    return _TextReportRow(
      label: label,
      value: formatCurrency(value),
      emphasized: emphasized,
      color: color,
    );
  }
}

class _TextReportRow extends StatelessWidget {
  const _TextReportRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.color,
  });

  final String label;
  final String value;
  final bool emphasized;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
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
            value,
            style: textTheme.bodyTextSmall?.copyWith(
              color: color ?? AppColors.textPrimary,
              fontWeight: emphasized ? FontWeight.w800 : FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportEmpty extends StatelessWidget {
  const _ReportEmpty({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return _ReportCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: Text(
            message,
            style: KoshvioTheme.getTextTheme(
              context,
            ).bodyTextSmall?.copyWith(color: AppColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class _GeneratedFooter extends StatelessWidget {
  const _GeneratedFooter({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final date = analytics.generatedAt;
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    final period = date.hour < 12 ? 'AM' : 'PM';
    return Text(
      'Generated ${formatShortDate(date)} at $hour:$minute $period • Koshvio',
      textAlign: TextAlign.center,
      style: textTheme.bodyMiniSubTitle?.copyWith(color: AppColors.muted),
    );
  }
}

String _quantity(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2);
}
