import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/purchase_entity.dart';

class PurchaseModel extends PurchaseEntity {
  const PurchaseModel({
    required super.id,
    required super.purchaseNumber,
    required super.businessId,
    required super.shopId,
    required super.items,
    required super.subtotal,
    required super.discount,
    required super.tax,
    required super.totalAmount,
    required super.paidAmount,
    required super.balanceDue,
    required super.paymentMethod,
    required super.paymentStatus,
    required super.status,
    super.supplierName,
    super.supplierPhone,
    super.note,
    required super.createdBy,
    required super.createdAt,
    super.payments,
    super.returnedQuantities,
  });

  factory PurchaseModel.fromFirestore(Map<String, dynamic> data, String id) {
    final rawItems = data['items'] as List<dynamic>? ?? const [];
    return PurchaseModel(
      id: id,
      purchaseNumber: data['purchase_number'] as String? ?? id,
      businessId: data['business_id'] as String? ?? '',
      shopId: data['shop_id'] as String? ?? '',
      items: rawItems
          .whereType<Map<String, dynamic>>()
          .map(PurchaseItemModel.fromMap)
          .toList(),
      subtotal: _double(data['subtotal']),
      discount: _double(data['discount']),
      tax: _double(data['tax']),
      totalAmount: _double(data['total_amount']),
      paidAmount: _double(data['paid_amount']),
      balanceDue: _double(data['balance_due']),
      paymentMethod: data['payment_method'] as String? ?? 'cash',
      paymentStatus: _paymentStatus(data['payment_status'] as String?),
      status: _purchaseStatus(data['status'] as String?),
      supplierName: data['supplier_name'] as String?,
      supplierPhone: data['supplier_phone'] as String?,
      note: data['note'] as String?,
      createdBy: data['created_by'] as String? ?? '',
      createdAt: (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      payments: (data['payments'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(
            (payment) => PurchasePaymentEntity(
              amount: _double(payment['amount']),
              method: payment['method'] as String? ?? 'cash',
              recordedBy: payment['recorded_by'] as String? ?? '',
              recordedAt:
                  (payment['recorded_at'] as Timestamp?)?.toDate() ??
                  DateTime.now(),
            ),
          )
          .toList(),
      returnedQuantities: Map<String, dynamic>.from(
        data['returned_quantities'] as Map? ?? const {},
      ).map((key, value) => MapEntry(key, _double(value))),
    );
  }
}

class PurchaseItemModel extends PurchaseItemEntity {
  const PurchaseItemModel({
    required super.productId,
    required super.productName,
    required super.sku,
    super.categoryId,
    super.categoryName,
    required super.quantity,
    required super.unitCost,
    required super.lineTotal,
  });

  factory PurchaseItemModel.fromMap(Map<String, dynamic> data) {
    return PurchaseItemModel(
      productId: data['product_id'] as String? ?? '',
      productName: data['product_name'] as String? ?? '',
      sku: data['sku'] as String? ?? '',
      categoryId: data['category_id'] as String?,
      categoryName: data['category_name'] as String?,
      quantity: _double(data['quantity']),
      unitCost: _double(data['unit_cost']),
      lineTotal: _double(data['line_total']),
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
      'unit_cost': unitCost,
      'line_total': lineTotal,
    };
  }
}

double _double(Object? value) => (value as num?)?.toDouble() ?? 0;

String _purchaseStatus(String? value) =>
    value == null || value == 'completed' ? 'posted' : value;

String _paymentStatus(String? value) =>
    value == null || value == 'credit' ? 'unpaid' : value;
