import 'package:equatable/equatable.dart';

enum StockMovementType {
  openingStock,
  purchasePost,
  purchaseVoid,
  purchaseReturn,
  sale,
  saleVoid,
  adjustmentGain,
  adjustmentLoss;

  static StockMovementType fromValue(String? value) {
    return switch (value) {
      'opening_stock' => openingStock,
      'purchase' || 'purchase_post' => purchasePost,
      'purchase_void' => purchaseVoid,
      'purchase_return' => purchaseReturn,
      'sale_void' => saleVoid,
      'adjustment_gain' => adjustmentGain,
      'adjustment_loss' || 'adjustment' || 'stock_adjustment' => adjustmentLoss,
      _ => sale,
    };
  }

  String get value => switch (this) {
    openingStock => 'opening_stock',
    purchasePost => 'purchase_post',
    purchaseVoid => 'purchase_void',
    purchaseReturn => 'purchase_return',
    sale => 'sale',
    saleVoid => 'sale_void',
    adjustmentGain => 'adjustment_gain',
    adjustmentLoss => 'adjustment_loss',
  };
}

class StockMovementEntity extends Equatable {
  const StockMovementEntity({
    required this.id,
    required this.businessId,
    required this.shopId,
    required this.productId,
    required this.type,
    required this.quantityDelta,
    required this.quantityBefore,
    required this.quantityAfter,
    required this.unitCost,
    required this.inventoryValueBefore,
    required this.inventoryValueAfter,
    this.purchaseId,
    this.saleId,
    this.adjustmentId,
    this.returnId,
    this.reason,
    this.note,
    required this.createdBy,
    required this.createdAt,
  });

  final String id;
  final String businessId;
  final String shopId;
  final String productId;
  final StockMovementType type;
  final double quantityDelta;
  final double quantityBefore;
  final double quantityAfter;
  final double unitCost;
  final double inventoryValueBefore;
  final double inventoryValueAfter;
  final String? purchaseId;
  final String? saleId;
  final String? adjustmentId;
  final String? returnId;
  final String? reason;
  final String? note;
  final String createdBy;
  final DateTime createdAt;

  @override
  List<Object?> get props => [id, type, quantityAfter, createdAt];
}

class StockAdjustmentRequest {
  const StockAdjustmentRequest({
    required this.businessId,
    required this.shopId,
    required this.productId,
    required this.countedQuantity,
    required this.reason,
    this.note,
    required this.idempotencyKey,
  });

  final String businessId;
  final String shopId;
  final String productId;
  final double countedQuantity;
  final String reason;
  final String? note;
  final String idempotencyKey;
}
