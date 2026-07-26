import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:syncfusion_flutter_charts/charts.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../../inventory/domain/entities/product_entity.dart';
import '../../../../core/pagination/paginated.dart';
import '../../../inventory/domain/repositories/product_repository.dart';
import '../../../purchases/domain/entities/purchase_entity.dart';
import '../../../purchases/domain/repositories/purchase_repository.dart';
import '../../../sales/domain/entities/sale_entity.dart';
import '../../../sales/domain/repositories/sales_repository.dart';
import '../../../shop/domain/entities/shop_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../domain/report_analytics.dart';
import 'generated_report_page.dart';

class ReportsDashboardPage extends StatelessWidget {
  const ReportsDashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ShopBloc, ShopState>(
      builder: (context, shopState) {
        if (shopState.status == ShopStatus.loading) {
          return const Center(child: CircularProgressIndicator());
        }
        final shop = shopState.activeShop;
        if (shop == null) {
          return const Center(child: Text('Create or select a shop first.'));
        }
        return _ReportsView(key: ValueKey(shop.id), shop: shop);
      },
    );
  }
}

enum _ReportPeriod {
  sevenDays,
  thirtyDays,
  ninetyDays,
  oneYear,
  month,
  year,
  custom,
}

const _monthNames = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class _ReportsView extends StatefulWidget {
  const _ReportsView({super.key, required this.shop});

  final ShopEntity shop;

  @override
  State<_ReportsView> createState() => _ReportsViewState();
}

class _ReportsViewState extends State<_ReportsView> {
  _ReportPeriod _period = _ReportPeriod.thirtyDays;
  DateTimeRange? _customRange;
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;
  List<SaleEntity> _sales = const [];
  List<ProductEntity> _products = const [];
  List<PurchaseEntity> _purchases = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ReportRange get _range {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    switch (_period) {
      case _ReportPeriod.sevenDays:
        return ReportRange(
          start: today.subtract(const Duration(days: 6)),
          endExclusive: tomorrow,
        );
      case _ReportPeriod.thirtyDays:
        return ReportRange(
          start: today.subtract(const Duration(days: 29)),
          endExclusive: tomorrow,
        );
      case _ReportPeriod.ninetyDays:
        return ReportRange(
          start: today.subtract(const Duration(days: 89)),
          endExclusive: tomorrow,
        );
      case _ReportPeriod.oneYear:
        return ReportRange(
          start: today.subtract(const Duration(days: 364)),
          endExclusive: tomorrow,
        );
      case _ReportPeriod.month:
        return ReportRange(
          start: DateTime(_selectedYear, _selectedMonth, 1),
          endExclusive: DateTime(_selectedYear, _selectedMonth + 1, 1),
        );
      case _ReportPeriod.year:
        return ReportRange(
          start: DateTime(_selectedYear, 1, 1),
          endExclusive: DateTime(_selectedYear + 1, 1, 1),
        );
      case _ReportPeriod.custom:
        final custom = _customRange;
        if (custom == null) {
          return ReportRange(
            start: today.subtract(const Duration(days: 29)),
            endExclusive: tomorrow,
          );
        }
        return ReportRange(
          start: DateTime(
            custom.start.year,
            custom.start.month,
            custom.start.day,
          ),
          endExclusive: DateTime(
            custom.end.year,
            custom.end.month,
            custom.end.day,
          ).add(const Duration(days: 1)),
        );
    }
  }

  // Analytics is expensive (multiple passes over the full sales list), so it is
  // memoized and only rebuilt when the underlying data or the range changes.
  // Every mutation point below invalidates the cache via `_invalidate()`.
  ReportAnalytics? _analyticsCache;

  ReportAnalytics get _analytics => _analyticsCache ??= ReportAnalytics.build(
    sales: _sales,
    products: _products,
    range: _range,
    purchases: _purchases,
  );

  void _invalidate() => _analyticsCache = null;

  String get _periodLabel {
    switch (_period) {
      case _ReportPeriod.sevenDays:
        return 'Last 7 days';
      case _ReportPeriod.thirtyDays:
        return 'Last 30 days';
      case _ReportPeriod.ninetyDays:
        return 'Last 90 days';
      case _ReportPeriod.oneYear:
        return 'Last 1 year';
      case _ReportPeriod.month:
        return '${_monthNames[_selectedMonth - 1]} $_selectedYear';
      case _ReportPeriod.year:
        return 'Year $_selectedYear';
      case _ReportPeriod.custom:
        final range = _range;
        return '${formatShortDate(range.start)} – '
            '${formatShortDate(range.endExclusive.subtract(const Duration(days: 1)))}';
    }
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    // Reports aggregate the full history, so fetch everything in one page.
    final salesResult = await sl<SalesRepository>().getSales(
      widget.shop.id,
      page: const PageQuery(limit: 100000),
    );
    final productResult = await sl<ProductRepository>().getProducts(
      ProductFilter(shopId: widget.shop.id),
      page: const PageQuery(limit: 100000),
    );
    final purchaseResult = await sl<PurchaseRepository>().getPurchases(
      widget.shop.id,
      page: const PageQuery(limit: 100000),
    );
    if (!mounted) return;

    var sales = <SaleEntity>[];
    var products = <ProductEntity>[];
    var purchases = <PurchaseEntity>[];
    String? error;
    salesResult.fold(
      (failure) => error = failure.message,
      (value) => sales = value.items,
    );
    productResult.fold(
      (failure) => error ??= failure.message,
      (value) => products = value.items,
    );
    purchaseResult.fold(
      (failure) => error ??= failure.message,
      (value) => purchases = value.items,
    );
    setState(() {
      _sales = sales;
      _products = products;
      _purchases = purchases;
      _error = error;
      _loading = false;
      _invalidate();
    });
  }

  Future<void> _selectCustomRange() async {
    final now = DateTime.now();
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: _customRange,
    );
    if (selected == null || !mounted) return;
    setState(() {
      _customRange = selected;
      _period = _ReportPeriod.custom;
      _invalidate();
    });
  }

  void _selectPeriod(_ReportPeriod period) {
    if (period == _ReportPeriod.custom) {
      _selectCustomRange();
      return;
    }
    setState(() {
      _period = period;
      _invalidate();
    });
  }

  void _onMonthYearChanged({required int year, required int month}) {
    setState(() {
      _selectedYear = year;
      if (month == 0) {
        _period = _ReportPeriod.year;
      } else {
        _selectedMonth = month;
        _period = _ReportPeriod.month;
      }
      _invalidate();
    });
  }

  void _generateReport() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GeneratedReportPage(
          shop: widget.shop,
          analytics: _analytics,
          periodLabel: _periodLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Reports',
        actions: [
          IconButton(
            tooltip: 'Refresh reports',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _sales.isEmpty && _products.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2.5));
    }
    if (_error != null && _sales.isEmpty && _products.isEmpty) {
      return _ReportError(message: _error!, onRetry: _load);
    }

    final analytics = _analytics;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(
          parent: BouncingScrollPhysics(),
        ),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          _ReportPeriodSelector(
            selected: _period,
            customRange: _customRange,
            onSelected: _selectPeriod,
          ),
          const SizedBox(height: 10),
          _MonthYearFilter(
            year: _selectedYear,
            month: _period == _ReportPeriod.year ? 0 : _selectedMonth,
            active:
                _period == _ReportPeriod.month || _period == _ReportPeriod.year,
            onChanged: _onMonthYearChanged,
          ),
          const SizedBox(height: 16),
          _ExecutiveSummary(analytics: analytics),
          const SizedBox(height: 14),
          _KpiGrid(analytics: analytics),
          const SizedBox(height: 24),
          const _SectionTitle(
            title: 'Sales & profit trend',
            subtitle: 'Net sales compared with gross profit',
          ),
          const SizedBox(height: 10),
          _TrendChart(analytics: analytics),
          const SizedBox(height: 24),
          const _SectionTitle(
            title: 'Product performance',
            subtitle: 'Products generating the most revenue',
          ),
          const SizedBox(height: 10),
          _ProductChart(analytics: analytics),
          const SizedBox(height: 24),
          const _SectionTitle(
            title: 'Category performance',
            subtitle: 'Revenue contribution by category',
          ),
          const SizedBox(height: 10),
          _CategoryChart(analytics: analytics),
          const SizedBox(height: 24),
          const _SectionTitle(
            title: 'Payment mix',
            subtitle: 'Collected revenue grouped by payment method',
          ),
          const SizedBox(height: 10),
          _PaymentChart(analytics: analytics),
          const SizedBox(height: 24),
          _InventorySnapshot(analytics: analytics),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _generateReport,
            icon: const Icon(Icons.description_outlined, size: 19),
            label: const Text('Generate detailed report'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(54),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              'Some report data could not be refreshed.',
              textAlign: TextAlign.center,
              style: KoshvioTheme.getTextTheme(
                context,
              ).bodyTextSmall?.copyWith(color: AppColors.warning),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReportPeriodSelector extends StatelessWidget {
  const _ReportPeriodSelector({
    required this.selected,
    required this.customRange,
    required this.onSelected,
  });

  final _ReportPeriod selected;
  final DateTimeRange? customRange;
  final ValueChanged<_ReportPeriod> onSelected;

  @override
  Widget build(BuildContext context) {
    final customLabel = selected == _ReportPeriod.custom && customRange != null
        ? '${customRange!.start.day}/${customRange!.start.month}–'
              '${customRange!.end.day}/${customRange!.end.month}'
        : 'Custom';
    return Row(
      children: [
        Expanded(
          child: _PeriodButton(
            label: '7 days',
            selected: selected == _ReportPeriod.sevenDays,
            onTap: () => onSelected(_ReportPeriod.sevenDays),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _PeriodButton(
            label: '30 days',
            selected: selected == _ReportPeriod.thirtyDays,
            onTap: () => onSelected(_ReportPeriod.thirtyDays),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _PeriodButton(
            label: '90 days',
            selected: selected == _ReportPeriod.ninetyDays,
            onTap: () => onSelected(_ReportPeriod.ninetyDays),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _PeriodButton(
            label: '1 year',
            selected: selected == _ReportPeriod.oneYear,
            onTap: () => onSelected(_ReportPeriod.oneYear),
          ),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: _PeriodButton(
            label: customLabel,
            selected: selected == _ReportPeriod.custom,
            onTap: () => onSelected(_ReportPeriod.custom),
          ),
        ),
      ],
    );
  }
}

class _PeriodButton extends StatelessWidget {
  const _PeriodButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Material(
      color: selected ? AppColors.primary : AppColors.card,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodyMiniSubTitle?.copyWith(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

class _MonthYearFilter extends StatelessWidget {
  const _MonthYearFilter({
    required this.year,
    required this.month,
    required this.active,
    required this.onChanged,
  });

  /// Selected year.
  final int year;

  /// Selected month (1–12), or 0 for the whole year.
  final int month;

  /// Whether the month/year filter currently drives the report.
  final bool active;

  final void Function({required int year, required int month}) onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final now = DateTime.now();
    final years = [for (var y = now.year; y >= now.year - 6; y--) y];
    final safeYear = years.contains(year) ? year : now.year;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: active ? AppColors.primaryLight : AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: active ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.calendar_month_rounded,
            size: 18,
            color: active ? AppColors.primaryDark : AppColors.textSecondary,
          ),
          const SizedBox(width: 8),
          Text(
            'By period',
            style: textTheme.bodyMiniSubTitle?.copyWith(
              color: active ? AppColors.primaryDark : AppColors.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Spacer(),
          _FilterDropdown<int>(
            value: month,
            items: [
              const DropdownMenuItem(value: 0, child: Text('Whole year')),
              for (var m = 1; m <= 12; m++)
                DropdownMenuItem(value: m, child: Text(_monthNames[m - 1])),
            ],
            onChanged: (value) => onChanged(year: safeYear, month: value ?? 0),
          ),
          const SizedBox(width: 8),
          _FilterDropdown<int>(
            value: safeYear,
            items: [
              for (final y in years)
                DropdownMenuItem(value: y, child: Text('$y')),
            ],
            onChanged: (value) =>
                onChanged(year: value ?? safeYear, month: month),
          ),
        ],
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          icon: const Icon(Icons.expand_more_rounded, size: 18),
          style: textTheme.bodyMiniSubTitle?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class _ExecutiveSummary extends StatelessWidget {
  const _ExecutiveSummary({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Performance summary',
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Compared with the previous period',
                      style: textTheme.bodyMiniSubTitle?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              _GrowthBadge(value: analytics.salesGrowth),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Net sales',
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            formatCurrency(analytics.netSales),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.headingLarge?.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
            ),
          ),
          const SizedBox(height: 17),
          Container(height: 1, color: AppColors.border),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SummaryMetric(
                  label: 'Gross profit',
                  value: formatCurrency(analytics.grossProfit),
                  valueColor: analytics.grossProfit >= 0
                      ? AppColors.primaryDark
                      : AppColors.danger,
                ),
              ),
              const _SummaryDivider(),
              Expanded(
                child: _SummaryMetric(
                  label: 'Margin',
                  value: '${analytics.grossMargin.toStringAsFixed(1)}%',
                ),
              ),
              const _SummaryDivider(),
              Expanded(
                child: _SummaryMetric(
                  label: 'Orders',
                  value: '${analytics.orders}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GrowthBadge extends StatelessWidget {
  const _GrowthBadge({required this.value});

  final double? value;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final positive = (value ?? 0) >= 0;
    final label = value == null
        ? 'New'
        : '${positive ? '+' : ''}${value!.toStringAsFixed(1)}%';
    final foreground = positive ? AppColors.primaryDark : AppColors.danger;
    final background = positive
        ? AppColors.primaryLight
        : AppColors.cashOutLight;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(
            positive ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 14,
            color: foreground,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: textTheme.bodyMiniSubTitle?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
            color: valueColor ?? AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _SummaryDivider extends StatelessWidget {
  const _SummaryDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 31,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: AppColors.border,
    );
  }
}

class _KpiGrid extends StatelessWidget {
  const _KpiGrid({required this.analytics});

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
              child: _KpiCard(
                label: 'Average order',
                value: formatCurrency(analytics.averageOrderValue),
                icon: Icons.receipt_long_outlined,
                color: const Color(0xFF2563EB),
              ),
            ),
            SizedBox(
              width: width,
              child: _KpiCard(
                label: 'Amount collected',
                value: formatCurrency(analytics.collected),
                icon: Icons.account_balance_wallet_outlined,
                color: AppColors.primary,
              ),
            ),
            SizedBox(
              width: width,
              child: _KpiCard(
                label: 'Outstanding',
                value: formatCurrency(analytics.outstanding),
                icon: Icons.schedule_rounded,
                color: AppColors.warning,
              ),
            ),
            SizedBox(
              width: width,
              child: _KpiCard(
                label: 'Units sold',
                value: _quantity(analytics.unitsSold),
                icon: Icons.shopping_bag_outlined,
                color: const Color(0xFF7C3AED),
              ),
            ),
            SizedBox(
              width: width,
              child: _KpiCard(
                label: 'Stock-in (${analytics.purchaseOrders})',
                value: formatCurrency(analytics.purchaseCost),
                icon: Icons.local_shipping_outlined,
                color: const Color(0xFF0F766E),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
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
                  style: textTheme.bodyTextMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodyMiniSubTitle?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});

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

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    if (analytics.trend.every((point) => point.sales == 0)) {
      return const _EmptyChart(message: 'No sales in this reporting period');
    }
    return _ChartCard(
      height: 300,
      child: SfCartesianChart(
        plotAreaBorderWidth: 0,
        legend: const Legend(isVisible: true, position: LegendPosition.bottom),
        tooltipBehavior: TooltipBehavior(enable: true),
        primaryXAxis: DateTimeAxis(
          majorGridLines: const MajorGridLines(width: 0),
          axisLine: const AxisLine(width: 0),
          edgeLabelPlacement: EdgeLabelPlacement.shift,
          labelStyle: KoshvioTheme.getTextTheme(
            context,
          ).bodyMiniSubTitle?.copyWith(color: AppColors.textSecondary),
        ),
        primaryYAxis: NumericAxis(
          majorTickLines: const MajorTickLines(size: 0),
          axisLine: const AxisLine(width: 0),
          majorGridLines: const MajorGridLines(
            color: AppColors.border,
            dashArray: [3, 3],
          ),
          labelFormat: '{value}',
          labelStyle: KoshvioTheme.getTextTheme(
            context,
          ).bodyMiniSubTitle?.copyWith(color: AppColors.textSecondary),
        ),
        series: <CartesianSeries<ReportTrendPoint, DateTime>>[
          SplineAreaSeries<ReportTrendPoint, DateTime>(
            name: 'Net sales',
            dataSource: analytics.trend,
            xValueMapper: (point, _) => point.start,
            yValueMapper: (point, _) => point.sales,
            color: AppColors.primary.withValues(alpha: 0.15),
            borderColor: AppColors.primary,
            borderWidth: 2.5,
            markerSettings: const MarkerSettings(
              isVisible: true,
              height: 5,
              width: 5,
            ),
          ),
          SplineSeries<ReportTrendPoint, DateTime>(
            name: 'Gross profit',
            dataSource: analytics.trend,
            xValueMapper: (point, _) => point.start,
            yValueMapper: (point, _) => point.profit,
            color: const Color(0xFF2563EB),
            width: 2,
            markerSettings: const MarkerSettings(
              isVisible: true,
              height: 4,
              width: 4,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductChart extends StatelessWidget {
  const _ProductChart({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    if (analytics.topProducts.isEmpty) {
      return const _EmptyChart(message: 'No product sales to compare');
    }
    return _ChartCard(
      height: 320,
      child: SfCartesianChart(
        plotAreaBorderWidth: 0,
        tooltipBehavior: TooltipBehavior(enable: true),
        primaryXAxis: CategoryAxis(
          majorGridLines: const MajorGridLines(width: 0),
          axisLine: const AxisLine(width: 0),
          labelStyle: KoshvioTheme.getTextTheme(
            context,
          ).bodyMiniSubTitle?.copyWith(color: AppColors.textSecondary),
        ),
        primaryYAxis: NumericAxis(
          majorTickLines: const MajorTickLines(size: 0),
          axisLine: const AxisLine(width: 0),
          majorGridLines: const MajorGridLines(
            color: AppColors.border,
            dashArray: [3, 3],
          ),
          labelStyle: KoshvioTheme.getTextTheme(
            context,
          ).bodyMiniSubTitle?.copyWith(color: AppColors.textSecondary),
        ),
        series: <CartesianSeries<ProductReportPoint, String>>[
          BarSeries<ProductReportPoint, String>(
            name: 'Revenue',
            dataSource: analytics.topProducts.reversed.toList(),
            xValueMapper: (point, _) => _shortLabel(point.name),
            yValueMapper: (point, _) => point.sales,
            color: AppColors.primary,
            borderRadius: const BorderRadius.horizontal(
              right: Radius.circular(5),
            ),
            width: 0.58,
          ),
        ],
      ),
    );
  }
}

class _CategoryChart extends StatelessWidget {
  const _CategoryChart({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    if (analytics.categories.isEmpty) {
      return const _EmptyChart(message: 'No category performance available');
    }
    return _ChartCard(
      height: 300,
      child: SfCartesianChart(
        plotAreaBorderWidth: 0,
        tooltipBehavior: TooltipBehavior(enable: true),
        primaryXAxis: CategoryAxis(
          majorGridLines: const MajorGridLines(width: 0),
          axisLine: const AxisLine(width: 0),
          labelRotation: -35,
          labelStyle: KoshvioTheme.getTextTheme(
            context,
          ).bodyMiniSubTitle?.copyWith(color: AppColors.textSecondary),
        ),
        primaryYAxis: NumericAxis(
          majorTickLines: const MajorTickLines(size: 0),
          axisLine: const AxisLine(width: 0),
          majorGridLines: const MajorGridLines(
            color: AppColors.border,
            dashArray: [3, 3],
          ),
          labelStyle: KoshvioTheme.getTextTheme(
            context,
          ).bodyMiniSubTitle?.copyWith(color: AppColors.textSecondary),
        ),
        series: <CartesianSeries<CategoryReportPoint, String>>[
          ColumnSeries<CategoryReportPoint, String>(
            name: 'Revenue',
            dataSource: analytics.categories,
            xValueMapper: (point, _) => _shortLabel(point.name),
            yValueMapper: (point, _) => point.sales,
            pointColorMapper: (point, index) =>
                _chartColors[index % _chartColors.length],
            borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
            width: 0.62,
          ),
        ],
      ),
    );
  }
}

class _PaymentChart extends StatelessWidget {
  const _PaymentChart({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    if (analytics.paymentMethods.isEmpty ||
        analytics.paymentMethods.every((point) => point.amount == 0)) {
      return const _EmptyChart(message: 'No collected payments to analyze');
    }
    return _ChartCard(
      height: 290,
      child: SfCircularChart(
        legend: const Legend(
          isVisible: true,
          position: LegendPosition.bottom,
          overflowMode: LegendItemOverflowMode.wrap,
        ),
        tooltipBehavior: TooltipBehavior(enable: true),
        series: <CircularSeries<PaymentReportPoint, String>>[
          DoughnutSeries<PaymentReportPoint, String>(
            dataSource: analytics.paymentMethods,
            xValueMapper: (point, _) => point.method,
            yValueMapper: (point, _) => point.amount,
            pointColorMapper: (point, index) =>
                _chartColors[index % _chartColors.length],
            innerRadius: '68%',
            radius: '86%',
            dataLabelSettings: DataLabelSettings(
              isVisible: true,
              labelPosition: ChartDataLabelPosition.outside,
              textStyle: KoshvioTheme.getTextTheme(context).bodyMiniSubTitle
                  ?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({required this.height, required this.child});

  final double height;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Container(
        height: height,
        padding: const EdgeInsets.fromLTRB(10, 14, 12, 8),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: AppColors.border),
        ),
        child: child,
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      height: 170,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.query_stats_rounded,
            size: 30,
            color: AppColors.muted,
          ),
          const SizedBox(height: 8),
          Text(
            message,
            style: textTheme.bodyTextSmall?.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _InventorySnapshot extends StatelessWidget {
  const _InventorySnapshot({required this.analytics});

  final ReportAnalytics analytics;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 39,
                height: 39,
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: const Icon(
                  Icons.inventory_2_outlined,
                  color: AppColors.primaryDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Inventory snapshot',
                      style: textTheme.bodyTextMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      '${analytics.activeProducts} active products',
                      style: textTheme.bodyTextSmall?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 15),
          _SnapshotRow(
            label: 'Inventory cost value',
            value: formatCurrency(analytics.inventoryValue),
          ),
          _SnapshotRow(
            label: 'Potential retail value',
            value: formatCurrency(analytics.retailStockValue),
          ),
          _SnapshotRow(
            label: 'Potential stock margin',
            value: formatCurrency(analytics.potentialStockMargin),
          ),
          const Divider(height: 22),
          Row(
            children: [
              Expanded(
                child: _StockCount(
                  label: 'Low stock',
                  value: analytics.lowStockProducts,
                  color: AppColors.warning,
                ),
              ),
              Expanded(
                child: _StockCount(
                  label: 'Out of stock',
                  value: analytics.outOfStockProducts,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SnapshotRow extends StatelessWidget {
  const _SnapshotRow({required this.label, required this.value});

  final String label;
  final String value;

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
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Text(
            value,
            style: textTheme.bodyTextSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StockCount extends StatelessWidget {
  const _StockCount({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 7),
        Text(
          '$value $label',
          style: textTheme.bodyTextSmall?.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ReportError extends StatelessWidget {
  const _ReportError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.analytics_outlined,
              size: 42,
              color: AppColors.muted,
            ),
            const SizedBox(height: 12),
            Text(
              'Could not load reports',
              style: textTheme.bodyTextLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              message,
              textAlign: TextAlign.center,
              style: textTheme.bodyTextSmall?.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}

const _chartColors = [
  AppColors.primary,
  Color(0xFF2563EB),
  Color(0xFF7C3AED),
  Color(0xFFF59E0B),
  Color(0xFF0F766E),
  Color(0xFFDB2777),
];

String _shortLabel(String value) {
  final clean = value.trim();
  if (clean.length <= 12) return clean;
  return '${clean.substring(0, 11)}…';
}

String _quantity(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2);
}
