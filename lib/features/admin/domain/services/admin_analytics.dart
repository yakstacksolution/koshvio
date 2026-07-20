import '../entities/admin_shop.dart';
import '../entities/subscription.dart';

/// Date-range presets driving the admin dashboard/report filters.
enum AdminRangePreset { today, week, month, year }

extension AdminRangePresetX on AdminRangePreset {
  String get label => switch (this) {
    AdminRangePreset.today => 'Today',
    AdminRangePreset.week => 'Week',
    AdminRangePreset.month => 'Month',
    AdminRangePreset.year => 'Year',
  };
}

class AdminDateRange {
  const AdminDateRange({required this.start, required this.endExclusive});

  final DateTime start;
  final DateTime endExclusive;

  bool contains(DateTime value) {
    final local = value.toLocal();
    return !local.isBefore(start) && local.isBefore(endExclusive);
  }

  /// Builds a range for [preset] ending at [now] (end-exclusive at next day).
  factory AdminDateRange.forPreset(AdminRangePreset preset, DateTime now) {
    final endExclusive = DateTime(
      now.year,
      now.month,
      now.day,
    ).add(const Duration(days: 1));
    final start = switch (preset) {
      AdminRangePreset.today => DateTime(now.year, now.month, now.day),
      AdminRangePreset.week => endExclusive.subtract(const Duration(days: 7)),
      AdminRangePreset.month => endExclusive.subtract(const Duration(days: 30)),
      AdminRangePreset.year => endExclusive.subtract(const Duration(days: 365)),
    };
    return AdminDateRange(start: start, endExclusive: endExclusive);
  }

  int get dayCount => endExclusive.difference(start).inDays;
}

/// Minimal sale record needed for platform analytics.
class SaleSummary {
  const SaleSummary({
    required this.amount,
    required this.cost,
    required this.profit,
    required this.createdAt,
  });

  final double amount;
  final double cost;
  final double profit;
  final DateTime createdAt;
}

/// Minimal purchase/restock record from stock_movements.
class PurchaseSummary {
  const PurchaseSummary({required this.amount, required this.createdAt});

  final double amount;
  final DateTime createdAt;
}

class AdminTrendPoint {
  const AdminTrendPoint({
    required this.date,
    required this.label,
    required this.primary,
    this.secondary = 0,
  });

  final DateTime date;
  final String label;
  final double primary;
  final double secondary;
}

class AdminCategoryCount {
  const AdminCategoryCount({required this.label, required this.value});
  final String label;
  final int value;
}

/// Aggregated numbers + series powering the admin dashboard.
class AdminStats {
  AdminStats._({
    required this.totalShops,
    required this.totalUsers,
    required this.activeShops,
    required this.blockedShops,
    required this.suspendedShops,
    required this.expiredShops,
    required this.totalSales,
    required this.totalPurchase,
    required this.grossProfit,
    required this.revenue,
    required this.shopGrowth,
    required this.salesTrend,
    required this.purchaseVsSales,
    required this.profitMargin,
    required this.subscriptionDistribution,
  });

  final int totalShops;
  final int totalUsers;
  final int activeShops;
  final int blockedShops;
  final int suspendedShops;
  final int expiredShops;
  final double totalSales;
  final double totalPurchase;
  final double grossProfit;
  final double revenue;
  final List<AdminTrendPoint> shopGrowth;
  final List<AdminTrendPoint> salesTrend;
  final List<AdminTrendPoint> purchaseVsSales;
  final List<AdminTrendPoint> profitMargin;
  final List<AdminCategoryCount> subscriptionDistribution;

  double get margin => totalSales == 0 ? 0 : (grossProfit / totalSales) * 100;

  factory AdminStats.build({
    required List<AdminShop> shops,
    required int totalUsers,
    required List<SaleSummary> sales,
    required List<PurchaseSummary> purchases,
    required AdminDateRange range,
    required DateTime now,
  }) {
    final rangeSales = sales.where((s) => range.contains(s.createdAt)).toList();
    final rangePurchases = purchases
        .where((p) => range.contains(p.createdAt))
        .toList();

    final totalSales = rangeSales.fold<double>(0, (a, s) => a + s.amount);
    final totalPurchase = rangePurchases.fold<double>(
      0,
      (a, p) => a + p.amount,
    );
    final grossProfit = rangeSales.fold<double>(0, (a, s) => a + s.profit);
    final collected = rangeSales.fold<double>(0, (a, s) => a + s.amount);

    var active = 0, blocked = 0, suspended = 0, expired = 0;
    final subCounts = <SubscriptionStatus, int>{};
    for (final shop in shops) {
      switch (shop.status) {
        case ShopAccessStatus.pending:
          break;
        case ShopAccessStatus.active:
          active++;
        case ShopAccessStatus.blocked:
          blocked++;
        case ShopAccessStatus.suspended:
          suspended++;
      }
      final effective = shop.subscription.effectiveStatus(now);
      if (effective == SubscriptionStatus.expired) expired++;
      subCounts[effective] = (subCounts[effective] ?? 0) + 1;
    }

    return AdminStats._(
      totalShops: shops.length,
      totalUsers: totalUsers,
      activeShops: active,
      blockedShops: blocked,
      suspendedShops: suspended,
      expiredShops: expired,
      totalSales: totalSales,
      totalPurchase: totalPurchase,
      grossProfit: grossProfit,
      revenue: collected,
      shopGrowth: _shopGrowth(shops, range),
      salesTrend: _bucket(range, rangeSales, (s) => s.amount, (s) => s.profit),
      purchaseVsSales: _purchaseVsSales(range, rangeSales, rangePurchases),
      profitMargin: _profitMargin(range, rangeSales),
      subscriptionDistribution: [
        AdminCategoryCount(
          label: 'Active',
          value: subCounts[SubscriptionStatus.active] ?? 0,
        ),
        AdminCategoryCount(
          label: 'Expired',
          value: subCounts[SubscriptionStatus.expired] ?? 0,
        ),
        AdminCategoryCount(
          label: 'Pending',
          value: subCounts[SubscriptionStatus.pending] ?? 0,
        ),
        AdminCategoryCount(
          label: 'None',
          value: subCounts[SubscriptionStatus.none] ?? 0,
        ),
      ],
    );
  }

  static int _intervalDays(AdminDateRange range) =>
      range.dayCount > 45 ? 7 : (range.dayCount <= 1 ? 1 : 1);

  static List<DateTime> _buckets(AdminDateRange range) {
    final interval = _intervalDays(range);
    final result = <DateTime>[];
    var cursor = range.start;
    while (cursor.isBefore(range.endExclusive)) {
      result.add(cursor);
      cursor = cursor.add(Duration(days: interval));
    }
    if (result.isEmpty) result.add(range.start);
    return result;
  }

  static List<AdminTrendPoint> _bucket<T>(
    AdminDateRange range,
    List<T> items,
    double Function(T) primary,
    double Function(T) secondary, {
    DateTime Function(T)? dateOf,
  }) {
    final interval = _intervalDays(range);
    final buckets = _buckets(range);
    return buckets.map((start) {
      final end = start.add(Duration(days: interval));
      double p = 0, s = 0;
      for (final item in items) {
        final d = (dateOf != null ? dateOf(item) : _dateOf(item)).toLocal();
        if (!d.isBefore(start) && d.isBefore(end)) {
          p += primary(item);
          s += secondary(item);
        }
      }
      return AdminTrendPoint(
        date: start,
        label: _shortDate(start),
        primary: p,
        secondary: s,
      );
    }).toList();
  }

  static DateTime _dateOf(Object? item) {
    if (item is SaleSummary) return item.createdAt;
    if (item is PurchaseSummary) return item.createdAt;
    return DateTime(2000);
  }

  static List<AdminTrendPoint> _shopGrowth(
    List<AdminShop> shops,
    AdminDateRange range,
  ) {
    final interval = _intervalDays(range);
    final buckets = _buckets(range);
    var cumulative = shops
        .where((s) => s.createdAt.toLocal().isBefore(range.start))
        .length;
    return buckets.map((start) {
      final end = start.add(Duration(days: interval));
      final added = shops.where((s) {
        final d = s.createdAt.toLocal();
        return !d.isBefore(start) && d.isBefore(end);
      }).length;
      cumulative += added;
      return AdminTrendPoint(
        date: start,
        label: _shortDate(start),
        primary: cumulative.toDouble(),
        secondary: added.toDouble(),
      );
    }).toList();
  }

  static List<AdminTrendPoint> _purchaseVsSales(
    AdminDateRange range,
    List<SaleSummary> sales,
    List<PurchaseSummary> purchases,
  ) {
    final interval = _intervalDays(range);
    final buckets = _buckets(range);
    return buckets.map((start) {
      final end = start.add(Duration(days: interval));
      double s = 0, p = 0;
      for (final sale in sales) {
        final d = sale.createdAt.toLocal();
        if (!d.isBefore(start) && d.isBefore(end)) s += sale.amount;
      }
      for (final purchase in purchases) {
        final d = purchase.createdAt.toLocal();
        if (!d.isBefore(start) && d.isBefore(end)) p += purchase.amount;
      }
      return AdminTrendPoint(
        date: start,
        label: _shortDate(start),
        primary: s,
        secondary: p,
      );
    }).toList();
  }

  static List<AdminTrendPoint> _profitMargin(
    AdminDateRange range,
    List<SaleSummary> sales,
  ) {
    final interval = _intervalDays(range);
    final buckets = _buckets(range);
    return buckets.map((start) {
      final end = start.add(Duration(days: interval));
      double amount = 0, profit = 0;
      for (final sale in sales) {
        final d = sale.createdAt.toLocal();
        if (!d.isBefore(start) && d.isBefore(end)) {
          amount += sale.amount;
          profit += sale.profit;
        }
      }
      final margin = amount == 0 ? 0.0 : (profit / amount) * 100;
      return AdminTrendPoint(
        date: start,
        label: _shortDate(start),
        primary: margin,
      );
    }).toList();
  }
}

const _monthNames = [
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

String _shortDate(DateTime date) =>
    '${date.day} ${_monthNames[date.month - 1]}';
