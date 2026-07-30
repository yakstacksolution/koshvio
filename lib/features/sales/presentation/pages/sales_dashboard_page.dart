import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/custom_app_bar.dart';
import '../../../../core/widgets/custom_fab.dart';
import '../../../../core/theme/koshvio_theme.dart';
import '../../../../core/utils/app_utils.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../injection_container.dart';
import '../../../shop/domain/entities/shop_entity.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../shop/presentation/bloc/shop_state.dart';
import '../../domain/entities/sale_entity.dart';
import '../bloc/sales_bloc.dart';
import '../services/sale_invoice_pdf.dart';
import 'new_sale_page.dart';
import 'sale_detail_page.dart';

class SalesDashboardPage extends StatelessWidget {
  const SalesDashboardPage({super.key});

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
        return BlocProvider(
          key: ValueKey(shop.id),
          create: (_) => sl<SalesBloc>()..add(LoadSalesRequested(shop.id)),
          child: _SalesView(shopId: shop.id),
        );
      },
    );
  }
}

enum _TimeFilter { today, sevenDays, thirtyDays, custom }

class _SalesView extends StatefulWidget {
  const _SalesView({required this.shopId});

  final String shopId;

  @override
  State<_SalesView> createState() => _SalesViewState();
}

class _SalesViewState extends State<_SalesView> {
  _TimeFilter _timeFilter = _TimeFilter.thirtyDays;
  DateTimeRange? _customRange;
  String? _categoryId;
  String? _productId;
  bool _showVoided = false;
  String _searchText = '';
  String? _printingSaleId;

  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 300) {
      context.read<SalesBloc>().add(const LoadMoreSalesRequested());
    }
  }

  List<SaleEntity> _filtered(List<SaleEntity> sales) {
    final now = DateTime.now();
    DateTime? start;
    DateTime? end;
    switch (_timeFilter) {
      case _TimeFilter.today:
        start = DateTime(now.year, now.month, now.day);
        end = start.add(const Duration(days: 1));
      case _TimeFilter.sevenDays:
        start = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 6));
        end = DateTime(
          now.year,
          now.month,
          now.day,
        ).add(const Duration(days: 1));
      case _TimeFilter.thirtyDays:
        start = DateTime(
          now.year,
          now.month,
          now.day,
        ).subtract(const Duration(days: 29));
        end = DateTime(
          now.year,
          now.month,
          now.day,
        ).add(const Duration(days: 1));
      case _TimeFilter.custom:
        final range = _customRange;
        if (range != null) {
          start = DateTime(
            range.start.year,
            range.start.month,
            range.start.day,
          );
          end = DateTime(
            range.end.year,
            range.end.month,
            range.end.day,
          ).add(const Duration(days: 1));
        }
    }

    return sales.where((sale) {
      final createdAt = sale.createdAt.toLocal();
      final query = _searchText.trim().toLowerCase();
      if (!_showVoided && sale.isVoided) return false;
      if (start != null && createdAt.isBefore(start)) return false;
      if (end != null && !createdAt.isBefore(end)) return false;
      if (_categoryId != null &&
          !sale.items.any((item) => item.categoryId == _categoryId)) {
        return false;
      }
      if (_productId != null &&
          !sale.items.any((item) => item.productId == _productId)) {
        return false;
      }
      if (query.isNotEmpty &&
          !sale.saleNumber.toLowerCase().contains(query) &&
          !(sale.customerName?.toLowerCase().contains(query) ?? false) &&
          !(sale.customerPhone?.toLowerCase().contains(query) ?? false) &&
          !sale.items.any(
            (item) =>
                item.productName.toLowerCase().contains(query) ||
                item.sku.toLowerCase().contains(query),
          )) {
        return false;
      }
      return true;
    }).toList();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _customRange,
    );
    if (range != null) {
      setState(() {
        _customRange = range;
        _timeFilter = _TimeFilter.custom;
      });
    }
  }

  Future<void> _newSale() async {
    final bloc = context.read<SalesBloc>();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            BlocProvider.value(value: bloc, child: const NewSalePage()),
      ),
    );
  }

  Future<void> _openSale(SaleEntity sale) async {
    final bloc = context.read<SalesBloc>();
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BlocProvider.value(
          value: bloc,
          child: SaleDetailPage(sale: sale),
        ),
      ),
    );
  }

  ShopEntity? _shopFor(SaleEntity sale) {
    final state = context.read<ShopBloc>().state;
    for (final shop in state.shops) {
      if (shop.id == sale.shopId) return shop;
    }
    return state.activeShop;
  }

  Future<void> _printInvoice(SaleEntity sale) async {
    final shop = _shopFor(sale);
    if (shop == null) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Shop details are unavailable for this invoice',
      );
      return;
    }

    setState(() => _printingSaleId = sale.id);
    try {
      final invoice = await SaleInvoicePdf.build(
        format: PdfPageFormat.a4,
        sale: sale,
        shop: shop,
      );
      await Printing.layoutPdf(
        name: 'Invoice-${sale.saleNumber}',
        onLayout: (_) async => invoice,
      );
    } on MissingPluginException catch (error, stackTrace) {
      debugPrint('Invoice printing plugin is unavailable: $error');
      debugPrintStack(stackTrace: stackTrace);
      if (mounted) {
        AppUtils.showSnackBar(
          context,
          MsgType.error,
          'Printing is unavailable. Restart the app and try again.',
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
      if (mounted) setState(() => _printingSaleId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: CustomAppBar(
        title: 'Sales',
        actions: [
          IconButton(
            onPressed: () => context.read<SalesBloc>().add(
              LoadSalesRequested(widget.shopId),
            ),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      floatingActionButton: CustomFab(
        onPressed: _newSale,
        icon: Icons.add_shopping_cart_rounded,
        label: 'New Sale',
      ),
      body: BlocConsumer<SalesBloc, SalesState>(
        listener: (context, state) {
          if (state.status == SalesStatus.failure &&
              state.errorMessage != null) {
            AppUtils.showSnackBar(context, MsgType.error, state.errorMessage!);
          }
        },
        builder: (context, state) {
          if (state.status == SalesStatus.loading && state.sales.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          final filtered = _filtered(state.sales);
          return RefreshIndicator(
            onRefresh: () async => context.read<SalesBloc>().add(
              LoadSalesRequested(widget.shopId),
            ),
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
              children: [
                _ProfitLossSummary(sales: filtered),
                const SizedBox(height: 16),
                _FilterPanel(
                  sales: state.sales,
                  timeFilter: _timeFilter,
                  categoryId: _categoryId,
                  productId: _productId,
                  showVoided: _showVoided,
                  onTimeChanged: (value) {
                    if (value == _TimeFilter.custom) {
                      _pickCustomRange();
                    } else {
                      setState(() => _timeFilter = value);
                    }
                  },
                  onCategoryChanged: (value) =>
                      setState(() => _categoryId = value),
                  onProductChanged: (value) =>
                      setState(() => _productId = value),
                  onShowVoidedChanged: (value) =>
                      setState(() => _showVoided = value),
                  onSearchChanged: (value) =>
                      setState(() => _searchText = value),
                ),
                const SizedBox(height: 18),
                if (filtered.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 50),
                    child: Center(
                      child: Text(
                        'No sales match these filters',
                        style: KoshvioTheme.getTextTheme(context).bodyTextMedium
                            ?.copyWith(color: AppColors.textSecondary),
                      ),
                    ),
                  )
                else
                  _SalesRecordList(
                    sales: filtered,
                    onTap: _openSale,
                    onPrint: _printInvoice,
                    printingSaleId: _printingSaleId,
                  ),
                if (!state.hasReachedMax) ...[
                  const SizedBox(height: 16),
                  Center(
                    child: state.isLoadingMore
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : Text(
                            'Scroll to load more',
                            style: KoshvioTheme.getTextTheme(context)
                                .bodyTextSmall
                                ?.copyWith(color: AppColors.textSecondary),
                          ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProfitLossSummary extends StatelessWidget {
  const _ProfitLossSummary({required this.sales});

  final List<SaleEntity> sales;

  @override
  Widget build(BuildContext context) {
    final active = sales.where((sale) => !sale.isVoided).toList();
    final netSales = active.fold<double>(0, (sum, sale) => sum + sale.netSales);
    final profit = active.fold<double>(
      0,
      (sum, sale) => sum + sale.grossProfit,
    );
    final outstanding = active.fold<double>(
      0,
      (sum, sale) => sum + sale.balanceDue,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 15),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _HeroMetric(
              label: 'Sales',
              value: netSales,
              icon: Icons.payments_outlined,
              color: AppColors.primary,
            ),
          ),
          const _SummaryDivider(),
          Expanded(
            child: _HeroMetric(
              label: profit >= 0 ? 'Profit' : 'Loss',
              value: profit.abs(),
              icon: profit >= 0
                  ? Icons.trending_up_rounded
                  : Icons.trending_down_rounded,
              color: profit >= 0 ? AppColors.success : AppColors.danger,
            ),
          ),
          const _SummaryDivider(),
          Expanded(
            child: _HeroMetric(
              label: 'Due',
              value: outstanding,
              icon: Icons.schedule_rounded,
              color: AppColors.warning,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final double value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 19, color: color),
        const SizedBox(height: 4),
        Text(
          value.toStringAsFixed(2),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.bodyTextLarge?.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          label,
          style: textTheme.bodyTextSmall?.copyWith(
            color: AppColors.textSecondary,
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
    return Container(width: 1, height: 42, color: AppColors.border);
  }
}

class _FilterPanel extends StatelessWidget {
  const _FilterPanel({
    required this.sales,
    required this.timeFilter,
    required this.categoryId,
    required this.productId,
    required this.showVoided,
    required this.onTimeChanged,
    required this.onCategoryChanged,
    required this.onProductChanged,
    required this.onShowVoidedChanged,
    required this.onSearchChanged,
  });

  final List<SaleEntity> sales;
  final _TimeFilter timeFilter;
  final String? categoryId;
  final String? productId;
  final bool showVoided;
  final ValueChanged<_TimeFilter> onTimeChanged;
  final ValueChanged<String?> onCategoryChanged;
  final ValueChanged<String?> onProductChanged;
  final ValueChanged<bool> onShowVoidedChanged;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) {
    final categories = <String, String>{};
    final products = <String, String>{};
    for (final sale in sales) {
      for (final item in sale.items) {
        if (item.categoryId != null) {
          categories[item.categoryId!] =
              item.categoryName ?? 'Unnamed category';
        }
        products[item.productId] = item.productName;
      }
    }
    final activeFilters =
        (categoryId == null ? 0 : 1) +
        (productId == null ? 0 : 1) +
        (showVoided ? 1 : 0);
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 44,
                child: TextField(
                  onChanged: onSearchChanged,
                  style: textTheme.bodyTextMedium,
                  decoration: InputDecoration(
                    hintText: 'Search sales',
                    hintStyle: textTheme.bodyTextMedium?.copyWith(
                      color: AppColors.muted,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded, size: 20),
                    filled: true,
                    fillColor: AppColors.card,
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              height: 44,
              child: OutlinedButton.icon(
                onPressed: () => _showFilters(context, categories, products),
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: Text(
                  activeFilters == 0 ? 'Filter' : 'Filter $activeFilters',
                  style: textTheme.bodyTextSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            _periodButton(context, 'Today', _TimeFilter.today),
            const SizedBox(width: 6),
            _periodButton(context, 'Week', _TimeFilter.sevenDays),
            const SizedBox(width: 6),
            _periodButton(context, 'Month', _TimeFilter.thirtyDays),
            const SizedBox(width: 6),
            _periodButton(context, 'Custom', _TimeFilter.custom),
          ],
        ),
      ],
    );
  }

  Future<void> _showFilters(
    BuildContext context,
    Map<String, String> categories,
    Map<String, String> products,
  ) async {
    var selectedCategory = categoryId;
    var selectedProduct = productId;
    var includeVoided = showVoided;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => SafeArea(
          top: false,
          bottom: true,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Filter sales',
                  style: KoshvioTheme.getTextTheme(
                    context,
                  ).headingSubTitle?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String?>(
                  initialValue: selectedCategory,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All categories'),
                    ),
                    for (final entry in categories.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => selectedCategory = value),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  initialValue: selectedProduct,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Product',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('All products'),
                    ),
                    for (final entry in products.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (value) =>
                      setSheetState(() => selectedProduct = value),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    'Include voided sales',
                    style: KoshvioTheme.getTextTheme(context).bodyTextMedium,
                  ),
                  value: includeVoided,
                  onChanged: (value) =>
                      setSheetState(() => includeVoided = value),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () {
                          onCategoryChanged(null);
                          onProductChanged(null);
                          onShowVoidedChanged(false);
                          Navigator.of(sheetContext).pop();
                        },
                        child: const Text('Clear'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () {
                          onCategoryChanged(selectedCategory);
                          onProductChanged(selectedProduct);
                          onShowVoidedChanged(includeVoided);
                          Navigator.of(sheetContext).pop();
                        },
                        child: const Text('Apply filters'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _periodButton(BuildContext context, String label, _TimeFilter value) {
    final selected = timeFilter == value;
    final textTheme = KoshvioTheme.getTextTheme(context);
    return Expanded(
      child: InkWell(
        onTap: () => onTimeChanged(value),
        borderRadius: BorderRadius.circular(9),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? AppColors.primary : AppColors.card,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: selected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Text(
            label,
            style: textTheme.bodyTextSmall?.copyWith(
              color: selected ? Colors.white : AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

class _SalesRecordList extends StatelessWidget {
  const _SalesRecordList({
    required this.sales,
    required this.onTap,
    required this.onPrint,
    required this.printingSaleId,
  });

  final List<SaleEntity> sales;
  final ValueChanged<SaleEntity> onTap;
  final ValueChanged<SaleEntity> onPrint;
  final String? printingSaleId;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final children = <Widget>[];
    final orderedSales = List<SaleEntity>.of(sales)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    String? previousGroup;
    for (final sale in orderedSales) {
      final group = _dayLabel(sale.createdAt);
      if (group != previousGroup) {
        children.add(
          Padding(
            padding: EdgeInsets.only(
              top: previousGroup == null ? 0 : 14,
              bottom: 8,
            ),
            child: Row(
              children: [
                Text(
                  group,
                  style: textTheme.bodyTextMedium?.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Divider(height: 1, color: AppColors.border),
                ),
              ],
            ),
          ),
        );
        previousGroup = group;
      }
      children.add(
        _SaleRecordCard(
          sale: sale,
          onTap: () => onTap(sale),
          onPrint: () => onPrint(sale),
          isPrinting: printingSaleId == sale.id,
        ),
      );
    }
    return Column(children: children);
  }
}

class _SaleRecordCard extends StatelessWidget {
  const _SaleRecordCard({
    required this.sale,
    required this.onTap,
    required this.onPrint,
    required this.isPrinting,
  });

  final SaleEntity sale;
  final VoidCallback onTap;
  final VoidCallback onPrint;
  final bool isPrinting;

  @override
  Widget build(BuildContext context) {
    final textTheme = KoshvioTheme.getTextTheme(context);
    final customer = sale.customerName?.trim();
    final phone = sale.customerPhone?.trim();
    final statusLabel = sale.isVoided
        ? 'Voided'
        : switch (sale.paymentStatus) {
            'paid' => 'Paid',
            'partial' => 'Partial',
            _ => 'Credit',
          };
    final statusColor = sale.isVoided
        ? AppColors.danger
        : sale.paymentStatus == 'paid'
        ? AppColors.success
        : AppColors.warning;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: sale.isVoided
                    ? AppColors.danger.withValues(alpha: 0.25)
                    : AppColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sale.saleNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyTextSmall?.copyWith(
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        statusLabel.toUpperCase(),
                        style: textTheme.bodyTextSmall?.copyWith(
                          color: statusColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Print invoice',
                      child: IconButton(
                        onPressed: isPrinting ? null : onPrint,
                        icon: isPrinting
                            ? const SizedBox(
                                width: 17,
                                height: 17,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.print_outlined, size: 19),
                        color: AppColors.primaryDark,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer == null || customer.isEmpty
                                ? 'Walk-in customer'
                                : customer,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyTextLarge?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (phone != null && phone.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              phone,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyTextSmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      formatCurrency(sale.totalAmount),
                      style: textTheme.bodyTextLarge?.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Divider(height: 1, color: AppColors.border),
                ),
                Wrap(
                  spacing: 14,
                  runSpacing: 7,
                  children: [
                    _SaleMeta(
                      icon: Icons.schedule_outlined,
                      text: _shortTime(sale.createdAt),
                    ),
                    _SaleMeta(
                      icon: Icons.inventory_2_outlined,
                      text:
                          '${sale.items.length} item${sale.items.length == 1 ? '' : 's'}',
                    ),
                    _SaleMeta(
                      icon: Icons.account_balance_wallet_outlined,
                      text: sale.paymentMethod.toUpperCase(),
                    ),
                    if (sale.balanceDue > 0)
                      _SaleMeta(
                        icon: Icons.pending_actions_outlined,
                        text: '${formatCurrency(sale.balanceDue)} due',
                        color: AppColors.warning,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SaleMeta extends StatelessWidget {
  const _SaleMeta({required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final foreground = color ?? AppColors.textSecondary;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: foreground),
        const SizedBox(width: 4),
        Text(
          text,
          style: KoshvioTheme.getTextTheme(context).bodyTextSmall?.copyWith(
            color: foreground,
            fontWeight: color == null ? FontWeight.w500 : FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

String _dayLabel(DateTime value) {
  final date = value.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(date.year, date.month, date.day);
  final difference = today.difference(day).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Yesterday';
  return formatShortDate(date);
}

String _shortTime(DateTime value) {
  final date = value.toLocal();
  final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
  return '$hour:${date.minute.toString().padLeft(2, '0')} '
      '${date.hour >= 12 ? 'PM' : 'AM'}';
}
