import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/sale_entity.dart';

class SaleModel extends SaleEntity {
  const SaleModel({
    required super.id,
    required super.saleNumber,
    required super.businessId,
    required super.shopId,
    required super.items,
    required super.subtotal,
    required super.discount,
    required super.netSales,
    required super.tax,
    required super.totalAmount,
    required super.costOfGoodsSold,
    required super.grossProfit,
    required super.paidAmount,
    required super.balanceDue,
    required super.paymentMethod,
    required super.paymentStatus,
    required super.status,
    super.customerName,
    super.customerPhone,
    super.note,
    required super.createdBy,
    required super.createdAt,
    super.voidedAt,
  });

  factory SaleModel.fromFirestore(Map<String, dynamic> data, String id) {
    final rawItems = data['items'] as List<dynamic>? ?? const [];
    return SaleModel(
      id: id,
      saleNumber: data['sale_number'] as String? ?? id,
      businessId: data['business_id'] as String? ?? '',
      shopId: data['shop_id'] as String? ?? '',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(SaleItemModel.fromMap)
          .toList(),
      subtotal: _double(data['subtotal']),
      discount: _double(data['discount']),
      netSales: _double(data['net_sales']),
      tax: _double(data['tax']),
      totalAmount: _double(data['total_amount']),
      costOfGoodsSold: _double(data['cost_of_goods_sold']),
      grossProfit: _double(data['gross_profit']),
      paidAmount: _double(data['paid_amount']),
      balanceDue: _double(data['balance_due']),
      paymentMethod: data['payment_method'] as String? ?? 'cash',
      paymentStatus: data['payment_status'] as String? ?? 'paid',
      status: data['status'] as String? ?? 'completed',
      customerName: data['customer_name'] as String?,
      customerPhone: data['customer_phone'] as String?,
      note: data['note'] as String?,
      createdBy: data['created_by'] as String? ?? '',
      createdAt: (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      voidedAt: (data['voided_at'] as Timestamp?)?.toDate(),
    );
  }
}

class SaleItemModel extends SaleItemEntity {
  const SaleItemModel({
    required super.productId,
    required super.productName,
    required super.sku,
    super.categoryId,
    super.categoryName,
    required super.quantity,
    required super.unitSellingPrice,
    required super.unitCost,
    required super.grossSales,
    required super.discount,
    required super.netSales,
    required super.costOfGoodsSold,
    required super.grossProfit,
  });

  factory SaleItemModel.fromMap(Map<String, dynamic> data) {
    return SaleItemModel(
      productId: data['product_id'] as String? ?? '',
      productName: data['product_name'] as String? ?? '',
      sku: data['sku'] as String? ?? '',
      categoryId: data['category_id'] as String?,
      categoryName: data['category_name'] as String?,
      quantity: _double(data['quantity']),
      unitSellingPrice: _double(data['unit_selling_price']),
      unitCost: _double(data['unit_cost']),
      grossSales: _double(data['gross_sales']),
      discount: _double(data['discount']),
      netSales: _double(data['net_sales']),
      costOfGoodsSold: _double(data['cost_of_goods_sold']),
      grossProfit: _double(data['gross_profit']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'product_id': productId,
      'product_name': productName,
      'sku': sku,
      'category_id': categoryId,
      'category_name': categoryName,
      'quantity': quantity,
      'unit_selling_price': unitSellingPrice,
      'unit_cost': unitCost,
      'gross_sales': grossSales,
      'discount': discount,
      'net_sales': netSales,
      'cost_of_goods_sold': costOfGoodsSold,
      'gross_profit': grossProfit,
    };
  }
}

double _double(Object? value) => (value as num?)?.toDouble() ?? 0;
