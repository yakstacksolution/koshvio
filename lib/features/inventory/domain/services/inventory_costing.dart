class InventoryCostSnapshot {
  const InventoryCostSnapshot({
    required this.quantity,
    required this.averageUnitCost,
    required this.inventoryValue,
  });

  final double quantity;
  final double averageUnitCost;
  final double inventoryValue;
}

class InventorySaleCost extends InventoryCostSnapshot {
  const InventorySaleCost({
    required super.quantity,
    required super.averageUnitCost,
    required super.inventoryValue,
    required this.costOfGoodsSold,
    required this.revenue,
    required this.grossProfit,
  });

  final double costOfGoodsSold;
  final double revenue;
  final double grossProfit;
}

/// Moving weighted-average inventory valuation.
///
/// Purchases blend their cost into the stock on hand. Sales consume stock at
/// the current average cost, so the average only changes when stock comes in.
abstract final class InventoryCosting {
  static InventoryCostSnapshot restock({
    required double currentQuantity,
    required double currentAverageUnitCost,
    required double addedQuantity,
    required double addedUnitCost,
    double? currentInventoryValue,
  }) {
    _requireNonNegative('Current quantity', currentQuantity);
    _requireNonNegative('Current average cost', currentAverageUnitCost);
    _requirePositive('Restock quantity', addedQuantity);
    _requireNonNegative('Restock unit cost', addedUnitCost);

    final valueBefore =
        currentInventoryValue ?? (currentQuantity * currentAverageUnitCost);
    _requireNonNegative('Current inventory value', valueBefore);

    final quantityAfter = currentQuantity + addedQuantity;
    final valueAfter = valueBefore + (addedQuantity * addedUnitCost);

    return InventoryCostSnapshot(
      quantity: quantityAfter,
      averageUnitCost: valueAfter / quantityAfter,
      inventoryValue: valueAfter,
    );
  }

  static InventorySaleCost sell({
    required double currentQuantity,
    required double currentAverageUnitCost,
    required double soldQuantity,
    required double sellingUnitPrice,
    double? currentInventoryValue,
  }) {
    _requireNonNegative('Current quantity', currentQuantity);
    _requireNonNegative('Current average cost', currentAverageUnitCost);
    _requirePositive('Sale quantity', soldQuantity);
    _requireNonNegative('Selling unit price', sellingUnitPrice);

    if (soldQuantity > currentQuantity) {
      throw StateError(
        'Only ${_displayQuantity(currentQuantity)} units are in stock',
      );
    }

    final valueBefore =
        currentInventoryValue ?? (currentQuantity * currentAverageUnitCost);
    _requireNonNegative('Current inventory value', valueBefore);

    final quantityAfter = currentQuantity - soldQuantity;
    final costOfGoodsSold = soldQuantity * currentAverageUnitCost;
    final revenue = soldQuantity * sellingUnitPrice;
    final rawValueAfter = valueBefore - costOfGoodsSold;
    final valueAfter = quantityAfter == 0 || rawValueAfter.abs() < 0.0000001
        ? 0.0
        : rawValueAfter;

    if (valueAfter < 0) {
      throw StateError('Inventory value cannot become negative');
    }

    return InventorySaleCost(
      quantity: quantityAfter,
      averageUnitCost: currentAverageUnitCost,
      inventoryValue: valueAfter,
      costOfGoodsSold: costOfGoodsSold,
      revenue: revenue,
      grossProfit: revenue - costOfGoodsSold,
    );
  }

  static void _requirePositive(String label, double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError('$label must be greater than zero');
    }
  }

  static void _requireNonNegative(String label, double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError('$label cannot be negative');
    }
  }

  static String _displayQuantity(double value) {
    return value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toString();
  }
}
