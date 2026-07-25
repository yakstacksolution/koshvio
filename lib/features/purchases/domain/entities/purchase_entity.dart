import 'package:equatable/equatable.dart';

/// A single line on a purchase (stock-in): a product bought at a unit cost.
class PurchaseItemEntity extends Equatable {
  const PurchaseItemEntity({
    required this.productId,
    required this.productName,
    required this.sku,
    this.categoryId,
    this.categoryName,
    required this.quantity,
    required this.unitCost,
    required this.lineTotal,
  });

  final String productId;
  final String productName;
  final String sku;
  final String? categoryId;
  final String? categoryName;
  final double quantity;
  final double unitCost;
  final double lineTotal;

  @override
  List<Object?> get props => [productId, quantity, unitCost, lineTotal];
}

class PurchasePaymentEntity extends Equatable {
  const PurchasePaymentEntity({
    required this.amount,
    required this.method,
    required this.recordedBy,
    required this.recordedAt,
  });

  final double amount;
  final String method;
  final String recordedBy;
  final DateTime recordedAt;

  @override
  List<Object?> get props => [amount, method, recordedAt];
}

/// A purchase / stock-in record. Increases inventory (mirror of a sale, which
/// decreases it). Kept intentionally close to [SaleEntity] for consistency.
class PurchaseEntity extends Equatable {
  const PurchaseEntity({
    required this.id,
    required this.purchaseNumber,
    required this.businessId,
    required this.shopId,
    required this.items,
    required this.subtotal,
    required this.discount,
    required this.tax,
    required this.totalAmount,
    required this.paidAmount,
    required this.balanceDue,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.status,
    this.supplierName,
    this.supplierPhone,
    this.note,
    required this.createdBy,
    required this.createdAt,
    this.payments = const [],
    this.returnedQuantities = const {},
  });

  final String id;
  final String purchaseNumber;
  final String businessId;
  final String shopId;
  final List<PurchaseItemEntity> items;
  final double subtotal;
  final double discount;
  final double tax;
  final double totalAmount;
  final double paidAmount;
  final double balanceDue;
  final String paymentMethod;
  final String paymentStatus;
  final String status;
  final String? supplierName;
  final String? supplierPhone;
  final String? note;
  final String createdBy;
  final DateTime createdAt;
  final List<PurchasePaymentEntity> payments;
  final Map<String, double> returnedQuantities;

  double get quantityReceived =>
      items.fold(0, (total, item) => total + item.quantity);

  PurchaseEntity copyWith({
    double? paidAmount,
    double? balanceDue,
    String? paymentMethod,
    String? paymentStatus,
    String? status,
    List<PurchasePaymentEntity>? payments,
    Map<String, double>? returnedQuantities,
  }) {
    return PurchaseEntity(
      id: id,
      purchaseNumber: purchaseNumber,
      businessId: businessId,
      shopId: shopId,
      items: items,
      subtotal: subtotal,
      discount: discount,
      tax: tax,
      totalAmount: totalAmount,
      paidAmount: paidAmount ?? this.paidAmount,
      balanceDue: balanceDue ?? this.balanceDue,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      status: status ?? this.status,
      supplierName: supplierName,
      supplierPhone: supplierPhone,
      note: note,
      createdBy: createdBy,
      createdAt: createdAt,
      payments: payments ?? this.payments,
      returnedQuantities: returnedQuantities ?? this.returnedQuantities,
    );
  }

  @override
  List<Object?> get props => [
    id,
    status,
    totalAmount,
    paidAmount,
    balanceDue,
    supplierName,
    createdAt,
    payments,
    returnedQuantities,
  ];
}

/// One line the user is composing on the new-purchase screen.
class PurchaseLineInput {
  const PurchaseLineInput({
    required this.productId,
    required this.productName,
    required this.sku,
    this.categoryId,
    this.categoryName,
    required this.quantity,
    required this.unitCost,
    required this.currentStock,
    required this.averageCost,
  });

  final String productId;
  final String productName;
  final String sku;
  final String? categoryId;
  final String? categoryName;
  final double quantity;
  final double unitCost;
  final double currentStock;
  final double averageCost;

  double get lineTotal => quantity * unitCost;

  PurchaseLineInput copyWith({double? quantity, double? unitCost}) {
    return PurchaseLineInput(
      productId: productId,
      productName: productName,
      sku: sku,
      categoryId: categoryId,
      categoryName: categoryName,
      quantity: quantity ?? this.quantity,
      unitCost: unitCost ?? this.unitCost,
      currentStock: currentStock,
      averageCost: averageCost,
    );
  }
}

class CreatePurchaseRequest {
  const CreatePurchaseRequest({
    required this.businessId,
    required this.shopId,
    required this.items,
    this.discount = 0,
    this.tax = 0,
    required this.paidAmount,
    required this.paymentMethod,
    this.supplierName,
    this.supplierPhone,
    this.note,
    this.purchaseId,
    this.idempotencyKey,
  });

  final String businessId;
  final String shopId;
  final List<PurchaseLineInput> items;
  final double discount;
  final double tax;
  final double paidAmount;
  final String paymentMethod;
  final String? supplierName;
  final String? supplierPhone;
  final String? note;
  final String? purchaseId;
  final String? idempotencyKey;
}

class PurchaseReturnLine {
  const PurchaseReturnLine({required this.productId, required this.quantity});

  final String productId;
  final double quantity;
}
