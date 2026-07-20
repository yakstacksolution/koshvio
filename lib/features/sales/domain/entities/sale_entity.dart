import 'package:equatable/equatable.dart';

class SaleItemEntity extends Equatable {
  const SaleItemEntity({
    required this.productId,
    required this.productName,
    required this.sku,
    this.categoryId,
    this.categoryName,
    required this.quantity,
    required this.unitSellingPrice,
    required this.unitCost,
    required this.grossSales,
    required this.discount,
    required this.netSales,
    required this.costOfGoodsSold,
    required this.grossProfit,
  });

  final String productId;
  final String productName;
  final String sku;
  final String? categoryId;
  final String? categoryName;
  final double quantity;
  final double unitSellingPrice;
  final double unitCost;
  final double grossSales;
  final double discount;
  final double netSales;
  final double costOfGoodsSold;
  final double grossProfit;

  @override
  List<Object?> get props => [
    productId,
    quantity,
    unitSellingPrice,
    unitCost,
    netSales,
    costOfGoodsSold,
  ];
}

class SaleEntity extends Equatable {
  const SaleEntity({
    required this.id,
    required this.saleNumber,
    required this.businessId,
    required this.shopId,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.netSales,
    required this.tax,
    required this.totalAmount,
    required this.costOfGoodsSold,
    required this.grossProfit,
    required this.paidAmount,
    required this.balanceDue,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    this.customerName,
    this.customerPhone,
    this.note,
    required this.createdBy,
    required this.createdAt,
    this.voidedAt,
  });

  final String id;
  final String saleNumber;
  final String businessId;
  final String shopId;
  final List<SaleItemEntity> items;
  final double subtotal;
  final double discount;
  final double netSales;
  final double tax;
  final double totalAmount;
  final double costOfGoodsSold;
  final double grossProfit;
  final double paidAmount;
  final double balanceDue;
  final String paymentMethod;
  final String paymentStatus;
  final String status;
  final String? customerName;
  final String? customerPhone;
  final String? note;
  final String createdBy;
  final DateTime createdAt;
  final DateTime? voidedAt;

  bool get isVoided => status == 'voided';
  double get quantitySold =>
      items.fold(0, (total, item) => total + item.quantity);

  SaleEntity copyWith({
    double? paidAmount,
    double? balanceDue,
    String? paymentStatus,
    String? status,
    DateTime? voidedAt,
  }) {
    return SaleEntity(
      id: id,
      saleNumber: saleNumber,
      businessId: businessId,
      shopId: shopId,
      items: items,
      subtotal: subtotal,
      discount: discount,
      netSales: netSales,
      tax: tax,
      totalAmount: totalAmount,
      costOfGoodsSold: costOfGoodsSold,
      grossProfit: grossProfit,
      paidAmount: paidAmount ?? this.paidAmount,
      balanceDue: balanceDue ?? this.balanceDue,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      status: status ?? this.status,
      customerName: customerName,
      customerPhone: customerPhone,
      note: note,
      createdBy: createdBy,
      createdAt: createdAt,
      voidedAt: voidedAt ?? this.voidedAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    status,
    totalAmount,
    costOfGoodsSold,
    grossProfit,
    paidAmount,
    balanceDue,
    customerName,
    customerPhone,
    note,
    createdAt,
  ];
}

class SaleLineInput {
  const SaleLineInput({
    required this.productId,
    required this.productName,
    required this.sku,
    this.categoryId,
    this.categoryName,
    required this.quantity,
    required this.unitSellingPrice,
    required this.estimatedUnitCost,
    required this.availableStock,
  });

  final String productId;
  final String productName;
  final String sku;
  final String? categoryId;
  final String? categoryName;
  final double quantity;
  final double unitSellingPrice;
  final double estimatedUnitCost;
  final double availableStock;

  SaleLineInput copyWith({double? quantity, double? unitSellingPrice}) {
    return SaleLineInput(
      productId: productId,
      productName: productName,
      sku: sku,
      categoryId: categoryId,
      categoryName: categoryName,
      quantity: quantity ?? this.quantity,
      unitSellingPrice: unitSellingPrice ?? this.unitSellingPrice,
      estimatedUnitCost: estimatedUnitCost,
      availableStock: availableStock,
    );
  }
}

class CreateSaleRequest {
  const CreateSaleRequest({
    required this.businessId,
    required this.shopId,
    required this.items,
    this.discount = 0,
    this.tax = 0,
    required this.paidAmount,
    required this.paymentMethod,
    this.customerName,
    this.customerPhone,
    this.note,
  });

  final String businessId;
  final String shopId;
  final List<SaleLineInput> items;
  final double discount;
  final double tax;
  final double paidAmount;
  final String paymentMethod;
  final String? customerName;
  final String? customerPhone;
  final String? note;
}
