import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/sales/domain/services/sale_calculator.dart';

void main() {
  group('SaleCalculator', () {
    test('calculates revenue, allocated discount, COGS, and profit', () {
      final result = SaleCalculator.calculate(
        lines: const [
          SaleCalculationInput(
            quantity: 2,
            unitSellingPrice: 150,
            unitCost: 100,
          ),
          SaleCalculationInput(
            quantity: 1,
            unitSellingPrice: 200,
            unitCost: 120,
          ),
        ],
        discount: 50,
        tax: 20,
        paidAmount: 470,
      );

      expect(result.subtotal, 500);
      expect(result.netSales, 450);
      expect(result.totalAmount, 470);
      expect(result.costOfGoodsSold, 320);
      expect(result.grossProfit, 130);
      expect(result.lines[0].discount, 30);
      expect(result.lines[1].discount, 20);
      expect(result.paymentStatus, 'paid');
      expect(result.balanceDue, 0);
    });

    test('supports partial payment and loss-making sales', () {
      final result = SaleCalculator.calculate(
        lines: const [
          SaleCalculationInput(
            quantity: 2,
            unitSellingPrice: 80,
            unitCost: 100,
          ),
        ],
        discount: 10,
        tax: 0,
        paidAmount: 50,
      );

      expect(result.grossProfit, -50);
      expect(result.paymentStatus, 'partial');
      expect(result.balanceDue, 100);
    });

    test('rejects excessive discount and payment', () {
      const lines = [
        SaleCalculationInput(quantity: 1, unitSellingPrice: 100, unitCost: 80),
      ];

      expect(
        () => SaleCalculator.calculate(
          lines: lines,
          discount: 101,
          tax: 0,
          paidAmount: 0,
        ),
        throwsArgumentError,
      );
      expect(
        () => SaleCalculator.calculate(
          lines: lines,
          discount: 0,
          tax: 0,
          paidAmount: 101,
        ),
        throwsArgumentError,
      );
    });
  });
}
