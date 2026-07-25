import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Reconciles denormalized product stock against the `stock_movements` ledger.
///
/// Every stock change (opening stock, sale, sale-void, purchase) appends a
/// movement carrying the authoritative post-state (`quantity_after`,
/// `inventory_value_after`). After an offline session, batched writes may have
/// been applied without cross-device isolation, so on reconnect we re-derive
/// each product's stock from its most recent movement and repair only clear
/// mismatches. It never zeroes or guesses: products with no movements are left
/// untouched.
class StockReconciler {
  StockReconciler({required this.firestore});

  final FirebaseFirestore firestore;

  static const _epsilon = 0.0001;

  /// Recomputes stock for every product in [shopId] from its ordered ledger.
  /// Safe to call repeatedly; a no-op when everything already agrees.
  Future<void> reconcile(String shopId) async {
    try {
      final products = await firestore
          .collection('products')
          .where('shop_id', isEqualTo: shopId)
          .get();
      final movements = await firestore
          .collection('stock_movements')
          .where('shop_id', isEqualTo: shopId)
          .get();

      final byProduct =
          <String, List<QueryDocumentSnapshot<Map<String, dynamic>>>>{};
      for (final doc in movements.docs) {
        final data = doc.data();
        final productId = data['product_id'] as String?;
        if (productId == null) continue;
        byProduct.putIfAbsent(productId, () => []).add(doc);
      }

      final batch = firestore.batch();
      var repairs = 0;
      for (final product in products.docs) {
        final ledger = byProduct[product.id];
        if (ledger == null || ledger.isEmpty) continue;
        ledger.sort((a, b) {
          final dateCompare = _createdAt(
            a.data()['created_at'],
          ).compareTo(_createdAt(b.data()['created_at']));
          return dateCompare != 0 ? dateCompare : a.id.compareTo(b.id);
        });
        double? derivedStock;
        double? derivedValue;
        var continuous = true;
        for (final movementDoc in ledger) {
          final movement = movementDoc.data();
          final before = (movement['quantity_before'] as num?)?.toDouble();
          final after = (movement['quantity_after'] as num?)?.toDouble();
          if (before == null ||
              after == null ||
              (derivedStock != null &&
                  (before - derivedStock).abs() > _epsilon)) {
            continuous = false;
            break;
          }
          derivedStock = after;
          derivedValue =
              (movement['inventory_value_after'] as num?)?.toDouble() ??
              derivedValue;
        }
        if (!continuous || derivedStock == null) continue;

        final data = product.data();
        final storedStock = (data['current_stock'] as num?)?.toDouble() ?? 0;
        final storedValue = (data['inventory_value'] as num?)?.toDouble() ?? 0;

        final stockOff = (storedStock - derivedStock).abs() > _epsilon;
        final valueOff =
            derivedValue != null &&
            (storedValue - derivedValue).abs() > _epsilon;
        if (!stockOff && !valueOff) continue;

        final minStock = (data['min_stock_level'] as num?)?.toDouble() ?? 0;
        final update = <String, Object?>{
          'current_stock': derivedStock,
          'is_low_stock': derivedStock > 0 && derivedStock <= minStock,
          'is_out_of_stock': derivedStock <= 0,
        };
        if (derivedValue != null) update['inventory_value'] = derivedValue;
        batch.update(product.reference, update);
        repairs++;
      }

      if (repairs > 0) {
        await batch.commit();
        debugPrint('StockReconciler: repaired $repairs product(s) for $shopId');
      }
    } catch (error) {
      // Reconciliation is best-effort; never surface as a user-facing failure.
      debugPrint('StockReconciler skipped: $error');
    }
  }

  DateTime _createdAt(Object? raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw) ?? DateTime(0);
    return DateTime(0);
  }
}
