class SaleCalculationInput {
  const SaleCalculationInput({
    required this.quantity,
    required this.unitSellingPrice,
    required this.unitCost,
  });

  final double quantity;
  final double unitSellingPrice;
  final double unitCost;
}

class SaleLineCalculation {
  const SaleLineCalculation({
    required this.grossSales,
    required this.discount,
    required this.netSales,
    required this.costOfGoodsSold,
    required this.grossProfit,
  });

  final double grossSales;
  final double discount;
  final double netSales;
  final double costOfGoodsSold;
  final double grossProfit;
}

class SaleCalculation {
  const SaleCalculation({
    required this.lines,
    required this.subtotal,
    required this.discount,
    required this.netSales,
    required this.tax,
    required this.totalAmount,
    required this.costOfGoodsSold,
    required this.grossProfit,
    required this.paidAmount,
    required this.balanceDue,
    required this.paymentStatus,
  });

  final List<SaleLineCalculation> lines;
  final double subtotal;
  final double discount;
  final double netSales;
  final double tax;
  final double totalAmount;
  final double costOfGoodsSold;
  final double grossProfit;
  final double paidAmount;
  final double balanceDue;
  final String paymentStatus;
}

abstract final class SaleCalculator {
  static SaleCalculation calculate({
    required List<SaleCalculationInput> lines,
    required double discount,
    required double tax,
    required double paidAmount,
  }) {
    if (lines.isEmpty) throw ArgumentError('A sale needs at least one product');
    _nonNegative('Discount', discount);
    _nonNegative('Tax', tax);
    _nonNegative('Paid amount', paidAmount);

    for (final line in lines) {
      _positive('Quantity', line.quantity);
      _nonNegative('Selling price', line.unitSellingPrice);
      _nonNegative('Unit cost', line.unitCost);
    }

    final subtotal = lines.fold<double>(
      0,
      (sum, line) => sum + (line.quantity * line.unitSellingPrice),
    );
    if (discount > subtotal) {
      throw ArgumentError('Discount cannot exceed the subtotal');
    }

    final netSales = subtotal - discount;
    final totalAmount = netSales + tax;
    if (paidAmount > totalAmount) {
      throw ArgumentError('Paid amount cannot exceed the sale total');
    }

    var allocatedDiscount = 0.0;
    final calculatedLines = <SaleLineCalculation>[];
    for (var index = 0; index < lines.length; index++) {
      final line = lines[index];
      final grossSales = line.quantity * line.unitSellingPrice;
      final lineDiscount = index == lines.length - 1
          ? discount - allocatedDiscount
          : subtotal == 0
          ? 0.0
          : discount * (grossSales / subtotal);
      allocatedDiscount += lineDiscount;
      final lineNetSales = grossSales - lineDiscount;
      final cogs = line.quantity * line.unitCost;
      calculatedLines.add(
        SaleLineCalculation(
          grossSales: grossSales,
          discount: lineDiscount,
          netSales: lineNetSales,
          costOfGoodsSold: cogs,
          grossProfit: lineNetSales - cogs,
        ),
      );
    }

    final cogs = calculatedLines.fold<double>(
      0,
      (sum, line) => sum + line.costOfGoodsSold,
    );
    final balanceDue = totalAmount - paidAmount;
    final paymentStatus = balanceDue.abs() < 0.0000001
        ? 'paid'
        : paidAmount <= 0
        ? 'unpaid'
        : 'partial';

    return SaleCalculation(
      lines: calculatedLines,
      subtotal: subtotal,
      discount: discount,
      netSales: netSales,
      tax: tax,
      totalAmount: totalAmount,
      costOfGoodsSold: cogs,
      grossProfit: netSales - cogs,
      paidAmount: paidAmount,
      balanceDue: balanceDue.abs() < 0.0000001 ? 0 : balanceDue,
      paymentStatus: paymentStatus,
    );
  }

  static void _positive(String label, double value) {
    if (!value.isFinite || value <= 0) {
      throw ArgumentError('$label must be greater than zero');
    }
  }

  static void _nonNegative(String label, double value) {
    if (!value.isFinite || value < 0) {
      throw ArgumentError('$label cannot be negative');
    }
  }
}
