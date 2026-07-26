import 'package:csv/csv.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../core/widgets/custom_app_bar.dart';
import '../../../../../core/utils/app_utils.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../injection_container.dart';
import '../../../domain/services/admin_analytics.dart';
import '../../cubit/admin_reports_cubit.dart';
import '../../widgets/admin_widgets.dart';

/// A report definition: how to summarize and tabulate the loaded stats.
class _ReportDef {
  const _ReportDef({
    required this.title,
    required this.icon,
    required this.summary,
    required this.columns,
    required this.rows,
    this.needsSales = false,
    this.needsPurchases = false,
    this.needsShops = false,
  });

  final String title;
  final IconData icon;
  final String Function(AdminStats) summary;
  final List<String> columns;
  final List<List<String>> Function(AdminStats) rows;
  final bool needsSales;
  final bool needsPurchases;
  final bool needsShops;
}

final _reports = <_ReportDef>[
  _ReportDef(
    title: 'Sales report',
    icon: Icons.trending_up_rounded,
    needsSales: true,
    summary: (s) => formatCurrency(s.totalSales),
    columns: const ['Period', 'Sales', 'Profit'],
    rows: (s) => s.salesTrend
        .map(
          (p) => [
            p.label,
            p.primary.toStringAsFixed(0),
            p.secondary.toStringAsFixed(0),
          ],
        )
        .toList(),
  ),
  _ReportDef(
    title: 'Purchase report',
    icon: Icons.shopping_cart_rounded,
    needsSales: true,
    needsPurchases: true,
    summary: (s) => formatCurrency(s.totalPurchase),
    columns: const ['Period', 'Purchase', 'Sales'],
    rows: (s) => s.purchaseVsSales
        .map(
          (p) => [
            p.label,
            p.secondary.toStringAsFixed(0),
            p.primary.toStringAsFixed(0),
          ],
        )
        .toList(),
  ),
  _ReportDef(
    title: 'Profit report',
    icon: Icons.savings_rounded,
    needsSales: true,
    summary: (s) => '${s.margin.toStringAsFixed(1)}% margin',
    columns: const ['Period', 'Margin %'],
    rows: (s) => s.profitMargin
        .map((p) => [p.label, p.primary.toStringAsFixed(1)])
        .toList(),
  ),
  _ReportDef(
    title: 'Shop growth report',
    icon: Icons.storefront_rounded,
    needsShops: true,
    summary: (s) => '${s.totalShops} shops',
    columns: const ['Period', 'Total', 'New'],
    rows: (s) => s.shopGrowth
        .map(
          (p) => [
            p.label,
            p.primary.toStringAsFixed(0),
            p.secondary.toStringAsFixed(0),
          ],
        )
        .toList(),
  ),
  _ReportDef(
    title: 'Subscription report',
    icon: Icons.card_membership_rounded,
    needsShops: true,
    summary: (s) => '${s.totalShops} shops',
    columns: const ['Status', 'Shops'],
    rows: (s) =>
        s.subscriptionDistribution.map((d) => [d.label, '${d.value}']).toList(),
  ),
];

class AdminReportsPage extends StatelessWidget {
  const AdminReportsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => sl<AdminReportsCubit>()..load(),
      child: const _ReportsView(),
    );
  }
}

class _ReportsView extends StatelessWidget {
  const _ReportsView();

  Future<void> _exportPdf(
    _ReportDef def,
    AdminStats stats,
    String range,
  ) async {
    final doc = pw.Document();
    final rows = def.rows(stats);
    doc.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Header(level: 0, text: 'KoshVio - ${def.title}'),
          pw.Text('Range: $range'),
          pw.Text('Summary: ${def.summary(stats)}'),
          pw.SizedBox(height: 12),
          pw.TableHelper.fromTextArray(
            headers: def.columns,
            data: rows,
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFDCFCE7),
            ),
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (format) => doc.save());
  }

  void _copyCsv(BuildContext context, _ReportDef def, AdminStats stats) {
    final data = [def.columns, ...def.rows(stats)];
    final csv = const ListToCsvConverter().convert(data);
    Clipboard.setData(ClipboardData(text: csv));
    AppUtils.showSnackBar(context, MsgType.success, 'CSV copied to clipboard');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: adminScaffold(context),
      appBar: CustomAppBar(
        title: 'Reports',
        backgroundColor: adminScaffold(context),
      ),
      body: BlocBuilder<AdminReportsCubit, AdminReportsState>(
        builder: (context, state) {
          final cubit = context.read<AdminReportsCubit>();
          final stats = state.stats;
          final rangeLabel = state.preset.label;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _ReportsHeader(stats: stats, state: state),
              const SizedBox(height: 12),
              AdminRangeChips(
                labels: AdminRangePreset.values.map((e) => e.label).toList(),
                selectedIndex: state.preset.index,
                onSelected: (i) =>
                    cubit.changeRange(AdminRangePreset.values[i]),
              ),
              if (state.error != null) ...[
                const SizedBox(height: 12),
                AdminErrorState(message: state.error!, onRetry: cubit.load),
              ],
              const SizedBox(height: 16),
              for (final def in _reports) ...[
                _ReportCard(
                  def: def,
                  stats: stats,
                  loading: _isReportLoading(def, state),
                  onPdf: () => _exportPdf(def, stats, rangeLabel),
                  onCsv: () => _copyCsv(context, def, stats),
                ),
                const SizedBox(height: 12),
              ],
            ],
          );
        },
      ),
    );
  }

  bool _isReportLoading(_ReportDef def, AdminReportsState state) {
    return (def.needsShops && state.shopsLoading) ||
        (def.needsSales && state.salesLoading) ||
        (def.needsPurchases && state.purchasesLoading);
  }
}

class _ReportsHeader extends StatelessWidget {
  const _ReportsHeader({required this.stats, required this.state});

  final AdminStats stats;
  final AdminReportsState state;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = constraints.maxWidth >= 620
            ? (constraints.maxWidth - 20) / 3
            : (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _ReportMetric(
              width: itemWidth,
              label: 'Sales',
              value: state.salesLoading
                  ? 'Loading'
                  : formatCurrency(stats.totalSales),
              icon: Icons.trending_up_rounded,
              color: AppColors.success,
            ),
            _ReportMetric(
              width: itemWidth,
              label: 'Purchase',
              value: state.purchasesLoading
                  ? 'Loading'
                  : formatCurrency(stats.totalPurchase),
              icon: Icons.shopping_cart_rounded,
              color: AppColors.primary,
            ),
            _ReportMetric(
              width: itemWidth,
              label: 'Margin',
              value: state.salesLoading
                  ? 'Loading'
                  : '${stats.margin.toStringAsFixed(1)}%',
              icon: Icons.savings_rounded,
              color: AppColors.warning,
            ),
            _ReportMetric(
              width: itemWidth,
              label: 'Shops',
              value: state.shopsLoading ? 'Loading' : '${stats.totalShops}',
              icon: Icons.storefront_rounded,
              color: AppColors.primaryDark,
            ),
          ],
        );
      },
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.width,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final double width;
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AdminCard(
        padding: const EdgeInsets.all(13),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, size: 18, color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: adminPrimaryText(context),
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    label,
                    style: TextStyle(
                      color: adminMutedText(context),
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  const _ReportCard({
    required this.def,
    required this.stats,
    required this.loading,
    required this.onPdf,
    required this.onCsv,
  });

  final _ReportDef def;
  final AdminStats stats;
  final bool loading;
  final VoidCallback onPdf;
  final VoidCallback onCsv;

  @override
  Widget build(BuildContext context) {
    final rows = loading ? <List<String>>[] : def.rows(stats).take(3).toList();
    return AdminCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(def.icon, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      def.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: adminPrimaryText(context),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      loading ? 'Loading data...' : def.summary(stats),
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Export PDF',
                onPressed: loading ? null : onPdf,
                icon: const Icon(Icons.picture_as_pdf_rounded),
              ),
              IconButton(
                tooltip: 'Copy CSV',
                onPressed: loading ? null : onCsv,
                icon: const Icon(Icons.table_chart_rounded),
              ),
            ],
          ),
          if (loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2),
          ] else if (rows.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ReportPreview(columns: def.columns, rows: rows),
          ],
        ],
      ),
    );
  }
}

class _ReportPreview extends StatelessWidget {
  const _ReportPreview({required this.columns, required this.rows});

  final List<String> columns;
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: adminScaffold(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: adminBorderColor(context)),
      ),
      child: Column(
        children: [
          _PreviewRow(values: columns, header: true),
          for (final row in rows) _PreviewRow(values: row, header: false),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.values, required this.header});

  final List<String> values;
  final bool header;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(
        children: [
          for (var index = 0; index < values.length; index++)
            Expanded(
              flex: index == 0 ? 2 : 1,
              child: Text(
                values[index],
                textAlign: index == 0 ? TextAlign.left : TextAlign.right,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: header
                      ? adminMutedText(context)
                      : adminPrimaryText(context),
                  fontSize: header ? 11 : 12,
                  fontWeight: header ? FontWeight.w700 : FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
