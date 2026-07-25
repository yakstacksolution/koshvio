import 'package:flutter_test/flutter_test.dart';
import 'package:kosh_vio/features/purchases/domain/entities/purchase_entity.dart';
import 'package:kosh_vio/features/purchases/domain/services/purchase_rules.dart';

void main() {
  const item = PurchaseItemEntity(
    productId: 'p1',
    productName: 'Rice',
    sku: 'SKU-1',
    quantity: 10,
    unitCost: 50,
    lineTotal: 500,
  );

  test('classifies unpaid, partial, and paid purchases', () {
    expect(PurchaseRules.paymentStatus(total: 500, paid: 0), 'unpaid');
    expect(PurchaseRules.paymentStatus(total: 500, paid: 200), 'partial');
    expect(PurchaseRules.paymentStatus(total: 500, paid: 500), 'paid');
  });

  test('rejects overpayment and computes an exact zero balance', () {
    expect(
      () => PurchaseRules.balanceAfterPayment(
        total: 500,
        paidBefore: 400,
        payment: 101,
      ),
      throwsArgumentError,
    );
    expect(
      PurchaseRules.balanceAfterPayment(
        total: 500,
        paidBefore: 400,
        payment: 100,
      ),
      0,
    );
  });

  test('tracks partial and full purchase returns', () {
    expect(PurchaseRules.returnableQuantity(item, const {'p1': 3}), 7);
    expect(
      PurchaseRules.statusAfterReturn(const [item], const {'p1': 3}),
      'partially_returned',
    );
    expect(
      PurchaseRules.statusAfterReturn(const [item], const {'p1': 10}),
      'returned',
    );
  });
}
