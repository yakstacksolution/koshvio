import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/inventory/domain/entities/product_entity.dart';
import 'package:kosh_vio/features/reports/domain/report_analytics.dart';
import 'package:kosh_vio/features/sales/domain/entities/sale_entity.dart';

void main() {
  test('builds filtered business metrics and excludes voided sales', () {
    final range = ReportRange(
      start: DateTime(2026, 7),
      endExclusive: DateTime(2026, 7, 8),
    );
    final analytics = ReportAnalytics.build(
      range: range,
      sales: [
        _sale(
          id: 'current',
          date: DateTime(2026, 7, 2),
          netSales: 100,
          profit: 40,
          paid: 80,
          due: 20,
        ),
        _sale(
          id: 'previous',
          date: DateTime(2026, 6, 28),
          netSales: 50,
          profit: 10,
          paid: 50,
        ),
        _sale(
          id: 'voided',
          date: DateTime(2026, 7, 3),
          netSales: 999,
          profit: 999,
          paid: 999,
          status: 'voided',
        ),
      ],
      products: [
        _product(id: 'product-1', stock: 2, minStock: 3, value: 200),
        _product(id: 'product-2', stock: 0, minStock: 1, value: 0),
      ],
    );

    expect(analytics.netSales, 100);
    expect(analytics.grossProfit, 40);
    expect(analytics.orders, 1);
    expect(analytics.collected, 80);
    expect(analytics.outstanding, 20);
    expect(analytics.salesGrowth, 100);
    expect(analytics.profitGrowth, 300);
    expect(analytics.lowStockProducts, 1);
    expect(analytics.outOfStockProducts, 1);
    expect(analytics.trend, hasLength(7));
    expect(analytics.topProducts.single.name, 'Milk');
    expect(analytics.categories.single.name, 'Dairy');
    expect(analytics.paymentMethods.single.method, 'Cash');
  });
}

SaleEntity _sale({
  required String id,
  required DateTime date,
  required double netSales,
  required double profit,
  required double paid,
  double due = 0,
  String status = 'completed',
}) {
  return SaleEntity(
    id: id,
    saleNumber: id,
    businessId: 'business',
    shopId: 'shop',
    items: [
      SaleItemEntity(
        productId: 'product-1',
        productName: 'Milk',
        sku: 'MILK-1',
        categoryId: 'dairy',
        categoryName: 'Dairy',
        quantity: 2,
        unitSellingPrice: netSales / 2,
        unitCost: (netSales - profit) / 2,
        grossSales: netSales,
        discount: 0,
        netSales: netSales,
        costOfGoodsSold: netSales - profit,
        grossProfit: profit,
      ),
    ],
    subtotal: netSales,
    discount: 0,
    netSales: netSales,
    tax: 0,
    totalAmount: netSales,
    costOfGoodsSold: netSales - profit,
    grossProfit: profit,
    paidAmount: paid,
    balanceDue: due,
    paymentMethod: 'cash',
    paymentStatus: due > 0 ? 'partial' : 'paid',
    status: status,
    createdBy: 'user',
    createdAt: date,
  );
}

ProductEntity _product({
  required String id,
  required double stock,
  required double minStock,
  required double value,
}) {
  return ProductEntity(
    id: id,
    businessId: 'business',
    shopId: 'shop',
    name: id,
    sku: id,
    unitId: 'piece',
    purchasePrice: stock == 0 ? 0 : value / stock,
    sellingPrice: 150,
    currentStock: stock,
    inventoryValue: value,
    minStockLevel: minStock,
    createdBy: 'user',
    createdAt: DateTime(2026),
  );
}
