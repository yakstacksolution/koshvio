import '../../inventory/domain/entities/product_entity.dart';
import '../../purchases/domain/entities/purchase_entity.dart';
import '../../sales/domain/entities/sale_entity.dart';

class ReportRange {
  const ReportRange({required this.start, required this.endExclusive});

  final DateTime start;
  final DateTime endExclusive;

  int get dayCount => endExclusive.difference(start).inDays;

  bool contains(DateTime value) {
    final local = value.toLocal();
    return !local.isBefore(start) && local.isBefore(endExclusive);
  }

  ReportRange get previous {
    final duration = endExclusive.difference(start);
    return ReportRange(start: start.subtract(duration), endExclusive: start);
  }
}

class ReportAnalytics {
  ReportAnalytics._({
    required this.range,
    required this.netSales,
    required this.grossProfit,
    required this.costOfGoodsSold,
    required this.totalBilled,
    required this.collected,
    required this.outstanding,
    required this.discount,
    required this.tax,
    required this.orders,
    required this.unitsSold,
    required this.salesGrowth,
    required this.profitGrowth,
    required this.orderGrowth,
    required this.inventoryValue,
    required this.retailStockValue,
    required this.activeProducts,
    required this.lowStockProducts,
    required this.outOfStockProducts,
    required this.trend,
    required this.topProducts,
    required this.categories,
    required this.paymentMethods,
    required this.purchaseCost,
    required this.purchaseOrders,
    required this.generatedAt,
  });

  factory ReportAnalytics.build({
    required List<SaleEntity> sales,
    required List<ProductEntity> products,
    required ReportRange range,
    List<PurchaseEntity> purchases = const [],
  }) {
    final currentPurchases = purchases.where(
      (purchase) => range.contains(purchase.createdAt),
    );
    final completed = sales.where((sale) => !sale.isVoided).toList();
    final current = completed.where((sale) => range.contains(sale.createdAt));
    final previous = completed.where(
      (sale) => range.previous.contains(sale.createdAt),
    );
    final currentSales = current.toList();
    final previousSales = previous.toList();
    final activeProductsList = products
        .where((product) => product.isActive)
        .toList();

    final netSales = _sumSales(currentSales, (sale) => sale.netSales);
    final grossProfit = _sumSales(currentSales, (sale) => sale.grossProfit);
    final previousNetSales = _sumSales(previousSales, (sale) => sale.netSales);
    final previousProfit = _sumSales(previousSales, (sale) => sale.grossProfit);

    return ReportAnalytics._(
      range: range,
      netSales: netSales,
      grossProfit: grossProfit,
      costOfGoodsSold: _sumSales(currentSales, (sale) => sale.costOfGoodsSold),
      totalBilled: _sumSales(currentSales, (sale) => sale.totalAmount),
      collected: _sumSales(currentSales, (sale) => sale.paidAmount),
      outstanding: _sumSales(currentSales, (sale) => sale.balanceDue),
      discount: _sumSales(currentSales, (sale) => sale.discount),
      tax: _sumSales(currentSales, (sale) => sale.tax),
      orders: currentSales.length,
      unitsSold: currentSales.fold(0, (sum, sale) => sum + sale.quantitySold),
      salesGrowth: _growth(netSales, previousNetSales),
      profitGrowth: _growth(grossProfit, previousProfit),
      orderGrowth: _growth(
        currentSales.length.toDouble(),
        previousSales.length.toDouble(),
      ),
      inventoryValue: activeProductsList.fold(
        0,
        (sum, product) => sum + product.inventoryValue,
      ),
      retailStockValue: activeProductsList.fold(
        0,
        (sum, product) => sum + (product.currentStock * product.sellingPrice),
      ),
      activeProducts: activeProductsList.length,
      lowStockProducts: activeProductsList
          .where((product) => product.stockStatus == StockStatus.low)
          .length,
      outOfStockProducts: activeProductsList
          .where((product) => product.stockStatus == StockStatus.outOfStock)
          .length,
      trend: _buildTrend(currentSales, range),
      topProducts: _buildProducts(currentSales),
      categories: _buildCategories(currentSales),
      paymentMethods: _buildPaymentMethods(currentSales),
      purchaseCost: currentPurchases.fold(
        0,
        (total, purchase) => total + purchase.totalAmount,
      ),
      purchaseOrders: currentPurchases.length,
      generatedAt: DateTime.now(),
    );
  }

  final ReportRange range;
  final double netSales;
  final double grossProfit;
  final double costOfGoodsSold;
  final double totalBilled;
  final double collected;
  final double outstanding;
  final double discount;
  final double tax;
  final int orders;
  final double unitsSold;
  final double? salesGrowth;
  final double? profitGrowth;
  final double? orderGrowth;
  final double inventoryValue;
  final double retailStockValue;
  final int activeProducts;
  final int lowStockProducts;
  final int outOfStockProducts;
  final List<ReportTrendPoint> trend;
  final List<ProductReportPoint> topProducts;
  final List<CategoryReportPoint> categories;
  final List<PaymentReportPoint> paymentMethods;

  /// Total cost of purchases (stock-in) recorded within the range.
  final double purchaseCost;
  final int purchaseOrders;

  final DateTime generatedAt;

  double get grossMargin => netSales == 0 ? 0 : (grossProfit / netSales) * 100;

  double get collectionRate =>
      totalBilled == 0 ? 0 : (collected / totalBilled) * 100;

  double get averageOrderValue => orders == 0 ? 0 : netSales / orders;

  double get potentialStockMargin => retailStockValue - inventoryValue;
}

class ReportTrendPoint {
  const ReportTrendPoint({
    required this.start,
    required this.label,
    required this.sales,
    required this.profit,
  });

  final DateTime start;
  final String label;
  final double sales;
  final double profit;
}

class ProductReportPoint {
  const ProductReportPoint({
    required this.id,
    required this.name,
    required this.quantity,
    required this.sales,
    required this.profit,
  });

  final String id;
  final String name;
  final double quantity;
  final double sales;
  final double profit;
}

class CategoryReportPoint {
  const CategoryReportPoint({
    required this.name,
    required this.sales,
    required this.profit,
    required this.quantity,
  });

  final String name;
  final double sales;
  final double profit;
  final double quantity;
}

class PaymentReportPoint {
  const PaymentReportPoint({
    required this.method,
    required this.amount,
    required this.orders,
  });

  final String method;
  final double amount;
  final int orders;
}

double _sumSales(
  Iterable<SaleEntity> sales,
  double Function(SaleEntity sale) value,
) => sales.fold(0, (sum, sale) => sum + value(sale));

double? _growth(double current, double previous) {
  if (previous == 0) return current == 0 ? 0 : null;
  return ((current - previous) / previous.abs()) * 100;
}

List<ReportTrendPoint> _buildTrend(List<SaleEntity> sales, ReportRange range) {
  final intervalDays = range.dayCount > 45 ? 7 : 1;
  final points = <ReportTrendPoint>[];
  var cursor = range.start;
  while (cursor.isBefore(range.endExclusive)) {
    final proposedEnd = cursor.add(Duration(days: intervalDays));
    final bucketEnd = proposedEnd.isAfter(range.endExclusive)
        ? range.endExclusive
        : proposedEnd;
    final bucketSales = sales.where((sale) {
      final date = sale.createdAt.toLocal();
      return !date.isBefore(cursor) && date.isBefore(bucketEnd);
    });
    points.add(
      ReportTrendPoint(
        start: cursor,
        label: _shortDate(cursor),
        sales: _sumSales(bucketSales, (sale) => sale.netSales),
        profit: _sumSales(bucketSales, (sale) => sale.grossProfit),
      ),
    );
    cursor = bucketEnd;
  }
  return points;
}

List<ProductReportPoint> _buildProducts(List<SaleEntity> sales) {
  final values = <String, ProductReportPoint>{};
  for (final sale in sales) {
    for (final item in sale.items) {
      final current = values[item.productId];
      values[item.productId] = ProductReportPoint(
        id: item.productId,
        name: item.productName,
        quantity: (current?.quantity ?? 0) + item.quantity,
        sales: (current?.sales ?? 0) + item.netSales,
        profit: (current?.profit ?? 0) + item.grossProfit,
      );
    }
  }
  final result = values.values.toList()
    ..sort((a, b) => b.sales.compareTo(a.sales));
  return result.take(6).toList();
}

List<CategoryReportPoint> _buildCategories(List<SaleEntity> sales) {
  final values = <String, CategoryReportPoint>{};
  for (final sale in sales) {
    for (final item in sale.items) {
      final name = item.categoryName?.trim().isNotEmpty == true
          ? item.categoryName!.trim()
          : 'Uncategorized';
      final current = values[name];
      values[name] = CategoryReportPoint(
        name: name,
        sales: (current?.sales ?? 0) + item.netSales,
        profit: (current?.profit ?? 0) + item.grossProfit,
        quantity: (current?.quantity ?? 0) + item.quantity,
      );
    }
  }
  final result = values.values.toList()
    ..sort((a, b) => b.sales.compareTo(a.sales));
  return result.take(6).toList();
}

List<PaymentReportPoint> _buildPaymentMethods(List<SaleEntity> sales) {
  final values = <String, PaymentReportPoint>{};
  for (final sale in sales) {
    final method = _titleCase(sale.paymentMethod);
    final current = values[method];
    values[method] = PaymentReportPoint(
      method: method,
      amount: (current?.amount ?? 0) + sale.paidAmount,
      orders: (current?.orders ?? 0) + 1,
    );
  }
  final result = values.values.toList()
    ..sort((a, b) => b.amount.compareTo(a.amount));
  return result;
}

String _shortDate(DateTime date) {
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
  return '${date.day} ${months[date.month - 1]}';
}

String _titleCase(String value) {
  final clean = value.trim().replaceAll('_', ' ');
  if (clean.isEmpty) return 'Other';
  return clean
      .split(' ')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
