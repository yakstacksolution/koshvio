import '../entities/purchase_entity.dart';

abstract final class PurchaseRules {
  static const epsilon = 0.0000001;

  static String paymentStatus({required double total, required double paid}) {
    if (!total.isFinite || total < 0 || !paid.isFinite || paid < 0) {
      throw ArgumentError('Purchase amounts cannot be negative');
    }
    if (paid > total + epsilon) {
      throw ArgumentError('Paid amount cannot exceed the purchase total');
    }
    if ((total - paid).abs() <= epsilon) return 'paid';
    return paid > 0 ? 'partial' : 'unpaid';
  }

  static double balanceAfterPayment({
    required double total,
    required double paidBefore,
    required double payment,
  }) {
    if (!payment.isFinite || payment <= 0) {
      throw ArgumentError('Payment must be greater than zero');
    }
    final paidAfter = paidBefore + payment;
    paymentStatus(total: total, paid: paidAfter);
    final balance = total - paidAfter;
    return balance.abs() <= epsilon ? 0 : balance;
  }

  static double returnableQuantity(
    PurchaseItemEntity item,
    Map<String, double> returned,
  ) {
    return (item.quantity - (returned[item.productId] ?? 0))
        .clamp(0, double.infinity)
        .toDouble();
  }

  static String statusAfterReturn(
    List<PurchaseItemEntity> items,
    Map<String, double> returned,
  ) {
    final fullyReturned = items.every(
      (item) => returnableQuantity(item, returned) <= epsilon,
    );
    return fullyReturned ? 'returned' : 'partially_returned';
  }

  static bool canVoid(PurchaseEntity purchase) {
    return purchase.status == 'posted' &&
        purchase.returnedQuantities.values.every(
          (quantity) => quantity.abs() <= epsilon,
        );
  }
}
