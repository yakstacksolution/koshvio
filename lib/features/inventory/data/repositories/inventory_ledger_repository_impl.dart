import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dartz/dartz.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/clock.dart';
import '../../domain/entities/stock_movement_entity.dart';
import '../../domain/repositories/inventory_ledger_repository.dart';

class InventoryLedgerRepositoryImpl implements InventoryLedgerRepository {
  InventoryLedgerRepositoryImpl({
    required this.firestore,
    required this.auth,
    required this.connectivity,
  });

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final ConnectivityService connectivity;

  @override
  Future<Either<Failure, List<StockMovementEntity>>> getMovements({
    required String shopId,
    String? productId,
    StockMovementType? type,
    int limit = 100,
  }) async {
    try {
      Query<Map<String, dynamic>> query = firestore
          .collection('stock_movements')
          .where('shop_id', isEqualTo: shopId);
      if (productId != null) {
        query = query.where('product_id', isEqualTo: productId);
      }
      final snapshot = await query.get();
      final movements =
          snapshot.docs
              .map((doc) {
                final data = doc.data();
                return StockMovementEntity(
                  id: doc.id,
                  businessId: data['business_id'] as String? ?? '',
                  shopId: data['shop_id'] as String? ?? '',
                  productId: data['product_id'] as String? ?? '',
                  type: StockMovementType.fromValue(data['type'] as String?),
                  quantityDelta: _number(data['quantity_delta']),
                  quantityBefore: _number(data['quantity_before']),
                  quantityAfter: _number(data['quantity_after']),
                  unitCost: _number(data['unit_cost']),
                  inventoryValueBefore: _number(data['inventory_value_before']),
                  inventoryValueAfter: _number(data['inventory_value_after']),
                  purchaseId: data['purchase_id'] as String?,
                  saleId: data['sale_id'] as String?,
                  adjustmentId: data['adjustment_id'] as String?,
                  returnId: data['return_id'] as String?,
                  reason: data['reason'] as String?,
                  note: data['note'] as String?,
                  createdBy: data['created_by'] as String? ?? '',
                  createdAt: _date(data['created_at']),
                );
              })
              .where((movement) => type == null || movement.type == type)
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final visibleMovements = movements.length <= limit
          ? movements
          : movements.take(limit).toList();
      return Right(visibleMovements);
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }

  @override
  Future<Either<Failure, void>> postAdjustment(
    StockAdjustmentRequest request,
  ) async {
    try {
      if (!await connectivity.isOnline) {
        throw Exception(
          'Connect to the internet before posting a stock adjustment',
        );
      }
      final userId = auth.currentUser?.uid;
      if (userId == null) throw Exception('Please log in first');
      if (!request.countedQuantity.isFinite || request.countedQuantity < 0) {
        throw Exception('Counted quantity cannot be negative');
      }
      if (request.reason.trim().isEmpty) {
        throw Exception('Adjustment reason is required');
      }

      final productRef = firestore
          .collection('products')
          .doc(request.productId);
      final adjustmentRef = firestore
          .collection('stock_adjustments')
          .doc(request.idempotencyKey);
      final movementRef = firestore
          .collection('stock_movements')
          .doc('adjustment_${request.idempotencyKey}');
      await firestore.runTransaction((transaction) async {
        final existing = await transaction.get(adjustmentRef);
        if (existing.exists) return;
        final productSnapshot = await transaction.get(productRef);
        if (!productSnapshot.exists) throw Exception('Product not found');
        final product = productSnapshot.data()!;
        if (product['shop_id'] != request.shopId) {
          throw Exception('Product does not belong to the active shop');
        }
        if (product['archived'] as bool? ?? false) {
          throw Exception('Archived products cannot be adjusted');
        }

        final before = _number(product['current_stock']);
        final averageCost = _number(product['purchase_price']);
        final valueBefore =
            (product['inventory_value'] as num?)?.toDouble() ??
            before * averageCost;
        final after = request.countedQuantity;
        final delta = after - before;
        if (delta.abs() < 0.0000001) {
          throw Exception('Counted quantity already matches current stock');
        }
        final valueAfter = after * averageCost;
        final minStock = _number(product['min_stock_level']);
        final timestamp = nowTs();

        transaction.update(productRef, {
          'current_stock': after,
          'inventory_value': valueAfter,
          'is_low_stock': after > 0 && after <= minStock,
          'is_out_of_stock': after <= 0,
          'updated_at': timestamp,
        });
        transaction.set(adjustmentRef, {
          'business_id': request.businessId,
          'shop_id': request.shopId,
          'product_id': request.productId,
          'expected_quantity': before,
          'counted_quantity': after,
          'quantity_delta': delta,
          'reason': request.reason.trim(),
          'note': _clean(request.note),
          'status': 'posted',
          'idempotency_key': request.idempotencyKey,
          'created_by': userId,
          'created_at': timestamp,
          'posted_at': timestamp,
        });
        transaction.set(movementRef, {
          'business_id': request.businessId,
          'shop_id': request.shopId,
          'product_id': request.productId,
          'adjustment_id': adjustmentRef.id,
          'type': delta > 0 ? 'adjustment_gain' : 'adjustment_loss',
          'quantity_delta': delta,
          'quantity_before': before,
          'quantity_after': after,
          'unit_cost': averageCost,
          'average_cost_before': averageCost,
          'average_cost_after': averageCost,
          'inventory_value_before': valueBefore,
          'inventory_value_after': valueAfter,
          'reason': request.reason.trim(),
          'note': _clean(request.note),
          'idempotency_key': request.idempotencyKey,
          'created_by': userId,
          'created_at': timestamp,
        });
      });
      return const Right(null);
    } catch (error) {
      return Left(ServerFailure(_message(error)));
    }
  }
}

double _number(Object? value) => (value as num?)?.toDouble() ?? 0;

DateTime _date(Object? value) {
  if (value is Timestamp) return value.toDate();
  if (value is DateTime) return value;
  return DateTime.tryParse(value?.toString() ?? '') ?? DateTime(0);
}

String? _clean(String? value) {
  final clean = value?.trim();
  return clean == null || clean.isEmpty ? null : clean;
}

String _message(Object error) =>
    error.toString().replaceFirst(RegExp(r'^(Exception|Bad state):\s*'), '');
