import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/inventory/domain/services/inventory_costing.dart';

void main() {
  group('InventoryCosting', () {
    test('blends a differently priced restock into remaining inventory', () {
      final afterFirstSale = InventoryCosting.sell(
        currentQuantity: 30,
        currentAverageUnitCost: 200,
        soldQuantity: 25,
        sellingUnitPrice: 250,
      );
      final afterRestock = InventoryCosting.restock(
        currentQuantity: afterFirstSale.quantity,
        currentAverageUnitCost: afterFirstSale.averageUnitCost,
        currentInventoryValue: afterFirstSale.inventoryValue,
        addedQuantity: 40,
        addedUnitCost: 192,
      );

      expect(afterFirstSale.quantity, 5);
      expect(afterFirstSale.inventoryValue, 1000);
      expect(afterRestock.quantity, 45);
      expect(afterRestock.inventoryValue, 8680);
      expect(afterRestock.averageUnitCost, closeTo(192.8888889, 0.000001));
    });

    test('sale keeps average cost and records COGS and profit', () {
      final result = InventoryCosting.sell(
        currentQuantity: 45,
        currentAverageUnitCost: 192.8888888889,
        currentInventoryValue: 8680,
        soldQuantity: 10,
        sellingUnitPrice: 240,
      );

      expect(result.quantity, 35);
      expect(result.averageUnitCost, closeTo(192.8888888889, 0.000001));
      expect(result.costOfGoodsSold, closeTo(1928.888888889, 0.000001));
      expect(result.inventoryValue, closeTo(6751.111111111, 0.000001));
      expect(result.revenue, 2400);
      expect(result.grossProfit, closeTo(471.111111111, 0.000001));
    });

    test('selling all stock leaves an exact zero inventory value', () {
      final result = InventoryCosting.sell(
        currentQuantity: 5,
        currentAverageUnitCost: 200,
        soldQuantity: 5,
        sellingUnitPrice: 250,
      );

      expect(result.quantity, 0);
      expect(result.inventoryValue, 0);
      expect(result.costOfGoodsSold, 1000);
    });

    test('a restock after selling out starts at the new purchase cost', () {
      final soldOut = InventoryCosting.sell(
        currentQuantity: 5,
        currentAverageUnitCost: 200,
        currentInventoryValue: 1000,
        soldQuantity: 5,
        sellingUnitPrice: 250,
      );
      final restocked = InventoryCosting.restock(
        currentQuantity: soldOut.quantity,
        currentAverageUnitCost: soldOut.averageUnitCost,
        currentInventoryValue: soldOut.inventoryValue,
        addedQuantity: 40,
        addedUnitCost: 192,
      );

      expect(restocked.quantity, 40);
      expect(restocked.averageUnitCost, 192);
      expect(restocked.inventoryValue, 7680);
    });

    test('supports fractional quantities and a sale below cost', () {
      final restocked = InventoryCosting.restock(
        currentQuantity: 2.5,
        currentAverageUnitCost: 100,
        addedQuantity: 1.5,
        addedUnitCost: 80,
      );
      final sold = InventoryCosting.sell(
        currentQuantity: restocked.quantity,
        currentAverageUnitCost: restocked.averageUnitCost,
        currentInventoryValue: restocked.inventoryValue,
        soldQuantity: 0.5,
        sellingUnitPrice: 70,
      );

      expect(restocked.averageUnitCost, 92.5);
      expect(sold.quantity, 3.5);
      expect(sold.grossProfit, -11.25);
      expect(sold.inventoryValue, 323.75);
    });

    test('rejects overselling and invalid quantities', () {
      expect(
        () => InventoryCosting.sell(
          currentQuantity: 5,
          currentAverageUnitCost: 200,
          soldQuantity: 6,
          sellingUnitPrice: 250,
        ),
        throwsStateError,
      );
      expect(
        () => InventoryCosting.restock(
          currentQuantity: 5,
          currentAverageUnitCost: 200,
          addedQuantity: 0,
          addedUnitCost: 192,
        ),
        throwsArgumentError,
      );
    });
  });
}
