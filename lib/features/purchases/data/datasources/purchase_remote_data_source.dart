import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/pagination/paginated.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/clock.dart';
import '../../../inventory/domain/services/inventory_costing.dart';
import '../../domain/entities/purchase_entity.dart';
import '../models/purchase_model.dart';

abstract class PurchaseRemoteDataSource {
  Future<PageResult<PurchaseModel>> getPurchases(
    String shopId, {
    PageQuery page,
  });
  Future<PurchaseModel> createPurchase(CreatePurchaseRequest request);
  Future<PurchaseModel> saveDraft(CreatePurchaseRequest request);
  Future<void> voidPurchase({
    required String purchaseId,
    required String reason,
  });
  Future<void> returnPurchase({
    required String purchaseId,
    required List<PurchaseReturnLine> lines,
    required String reason,
  });
  Future<void> recordPayment({
    required String purchaseId,
    required double amount,
    required String method,
  });
}

class PurchaseRemoteDataSourceImpl implements PurchaseRemoteDataSource {
  PurchaseRemoteDataSourceImpl({
    required this.firestore,
    required this.auth,
    required this.connectivity,
  });

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final ConnectivityService connectivity;

  CollectionReference<Map<String, dynamic>> get _purchases =>
      firestore.collection('purchases');
  CollectionReference<Map<String, dynamic>> get _products =>
      firestore.collection('products');
  CollectionReference<Map<String, dynamic>> get _movements =>
      firestore.collection('stock_movements');

  @override
  Future<PageResult<PurchaseModel>> getPurchases(
    String shopId, {
    PageQuery page = const PageQuery(),
  }) async {
    Query<Map<String, dynamic>> query = _purchases
        .where('shop_id', isEqualTo: shopId)
        .orderBy('created_at', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .limit(_firestoreLimit(page.limit));
    final cursor = page.startAfter;
    if (cursor != null) query = query.startAfterDocument(cursor);
    QuerySnapshot<Map<String, dynamic>> snapshot;
    try {
      snapshot = await query.get();
    } on FirebaseException catch (error) {
      if (!{'failed-precondition', 'invalid-argument'}.contains(error.code)) {
        rethrow;
      }
      final fallback = await _purchases
          .where('shop_id', isEqualTo: shopId)
          .get();
      final purchases =
          fallback.docs
              .map((doc) => PurchaseModel.fromFirestore(doc.data(), doc.id))
              .toList()
            ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return PageResult(items: purchases, hasMore: false);
    }
    final purchases = snapshot.docs
        .map((doc) => PurchaseModel.fromFirestore(doc.data(), doc.id))
        .toList();
    return PageResult(
      items: purchases,
      cursor: snapshot.docs.isNotEmpty ? snapshot.docs.last : page.startAfter,
      hasMore: snapshot.docs.length == page.limit,
    );
  }

  @override
  Future<PurchaseModel> saveDraft(CreatePurchaseRequest request) async {
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (request.items.isEmpty) throw Exception('Add at least one product');
    final purchaseId = _cleanDocumentId(request.purchaseId);
    final reference = purchaseId == null
        ? _purchases.doc()
        : _purchases.doc(purchaseId);
    if (purchaseId != null) {
      final existing = await reference.get();
      if (existing.exists &&
          (existing.data()?['status'] as String? ?? 'draft') != 'draft') {
        throw Exception('Only draft purchases can be edited');
      }
    }
    for (final item in request.items) {
      _validateLineInput(item);
    }
    final items = request.items
        .map(
          (item) => PurchaseItemModel(
            productId: item.productId,
            productName: item.productName,
            sku: item.sku,
            categoryId: item.categoryId,
            categoryName: item.categoryName,
            quantity: item.quantity,
            unitCost: item.unitCost,
            lineTotal: item.lineTotal,
          ),
        )
        .toList();
    final subtotal = items.fold<double>(
      0,
      (totalValue, item) => totalValue + item.lineTotal,
    );
    final total = (subtotal - request.discount + request.tax)
        .clamp(0, double.infinity)
        .toDouble();
    final timestamp = nowTs();
    final number = 'DRAFT-${_shortId(reference.id, 6)}';
    final data = {
      'purchase_number': number,
      'business_id': request.businessId,
      'shop_id': request.shopId,
      'items': items.map((item) => item.toMap()).toList(),
      'item_count': items.length,
      'quantity_received': 0,
      'subtotal': subtotal,
      'discount': request.discount,
      'tax': request.tax,
      'total_amount': total,
      'paid_amount': 0,
      'balance_due': total,
      'payment_method': request.paymentMethod,
      'payment_status': 'unpaid',
      'status': 'draft',
      'supplier_name': _clean(request.supplierName),
      'supplier_phone': _clean(request.supplierPhone),
      'note': _clean(request.note),
      'idempotency_key': request.idempotencyKey,
      'created_by': userId,
      'created_at': timestamp,
      'updated_at': timestamp,
    };
    // Firestore persists the write in its local queue while offline. Do not
    // await the server acknowledgement: drafts are intentionally offline-first.
    unawaited(reference.set(data, SetOptions(merge: true)));
    return PurchaseModel.fromFirestore(data, reference.id);
  }

  @override
  Future<PurchaseModel> createPurchase(CreatePurchaseRequest request) async {
    if (!await connectivity.isOnline) {
      throw Exception(
        'Connect to the internet before posting this purchase. You can save it as a draft while offline.',
      );
    }
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (request.items.isEmpty) throw Exception('Add at least one product');
    if (request.items.map((item) => item.productId).toSet().length !=
        request.items.length) {
      throw Exception('A product can only appear once in a purchase');
    }

    final purchaseId = _cleanDocumentId(request.purchaseId);
    final purchaseRef = purchaseId == null
        ? _purchases.doc()
        : _purchases.doc(purchaseId);
    final purchaseNumber =
        'PUR-${DateTime.now().millisecondsSinceEpoch}-${_shortId(purchaseRef.id, 4)}';
    final createdAt = DateTime.now();
    final createdTs = nowTs();
    final existingPurchase = await purchaseRef.get(
      const GetOptions(source: Source.server),
    );
    if (existingPurchase.exists) {
      final existingStatus =
          existingPurchase.data()?['status'] as String? ?? 'draft';
      if ([
        'posted',
        'completed',
        'partially_returned',
        'returned',
      ].contains(existingStatus)) {
        return PurchaseModel.fromFirestore(
          existingPurchase.data()!,
          existingPurchase.id,
        );
      }
      if (existingStatus != 'draft') {
        throw Exception('This purchase can no longer be posted');
      }
    }

    var resolvedBusinessId = request.businessId.trim();
    final purchaseItems = <PurchaseItemModel>[];
    var subtotal = 0.0;
    late double total;
    late double paid;
    late double balance;
    late String paymentStatus;

    await firestore.runTransaction((batch) async {
      purchaseItems.clear();
      subtotal = 0;
      final productSnapshots =
          <String, DocumentSnapshot<Map<String, dynamic>>>{};
      for (final item in request.items) {
        _validateLineInput(item);
        productSnapshots[item.productId] = await batch.get(
          _products.doc(item.productId),
        );
      }
      final freshPurchase = await batch.get(purchaseRef);
      if (freshPurchase.exists) {
        final status = freshPurchase.data()?['status'] as String? ?? 'draft';
        if (status != 'draft') {
          throw Exception('This purchase has already been posted');
        }
      }

      for (final input in request.items) {
        final snapshot = productSnapshots[input.productId];
        if (snapshot == null || !snapshot.exists) {
          throw Exception('${input.productName} no longer exists');
        }
        final product = snapshot.data()!;
        if (product['shop_id'] != request.shopId) {
          throw Exception('Product does not belong to the active shop');
        }
        final productBusinessId = (product['business_id'] as String? ?? '')
            .trim();
        if (resolvedBusinessId.isEmpty) resolvedBusinessId = productBusinessId;

        final quantityBefore =
            (product['current_stock'] as num?)?.toDouble() ?? 0;
        final averageCostBefore =
            (product['purchase_price'] as num?)?.toDouble() ?? 0;
        final inventoryValueBefore =
            (product['inventory_value'] as num?)?.toDouble() ??
            (quantityBefore * averageCostBefore);
        final minStock = (product['min_stock_level'] as num?)?.toDouble() ?? 0;

        final result = InventoryCosting.restock(
          currentQuantity: quantityBefore,
          currentAverageUnitCost: averageCostBefore,
          currentInventoryValue: inventoryValueBefore,
          addedQuantity: input.quantity,
          addedUnitCost: input.unitCost,
        );

        batch.update(_products.doc(input.productId), {
          if (resolvedBusinessId.isNotEmpty &&
              product['business_id'] != resolvedBusinessId)
            'business_id': resolvedBusinessId,
          'current_stock': result.quantity,
          'purchase_price': result.averageUnitCost,
          'last_purchase_price': input.unitCost,
          'inventory_value': result.inventoryValue,
          'is_low_stock': result.quantity > 0 && result.quantity <= minStock,
          'is_out_of_stock': result.quantity <= 0,
          'updated_at': createdTs,
        });

        batch.set(_movements.doc(), {
          'business_id': resolvedBusinessId,
          'shop_id': request.shopId,
          'product_id': input.productId,
          'purchase_id': purchaseRef.id,
          'type': 'purchase_post',
          'idempotency_key': request.idempotencyKey ?? purchaseRef.id,
          'quantity_delta': input.quantity,
          'quantity_before': quantityBefore,
          'quantity_after': result.quantity,
          'unit_cost': input.unitCost,
          'average_cost_before': averageCostBefore,
          'average_cost_after': result.averageUnitCost,
          'inventory_value_before': inventoryValueBefore,
          'inventory_value_after': result.inventoryValue,
          'cost_of_goods_sold': 0,
          'revenue': 0,
          'gross_profit': 0,
          'created_by': userId,
          'created_at': createdTs,
        });

        final lineTotal = input.quantity * input.unitCost;
        subtotal += lineTotal;
        purchaseItems.add(
          PurchaseItemModel(
            productId: input.productId,
            productName: input.productName,
            sku: input.sku,
            categoryId: input.categoryId,
            categoryName: input.categoryName,
            quantity: input.quantity,
            unitCost: input.unitCost,
            lineTotal: lineTotal,
          ),
        );
      }

      if (resolvedBusinessId.isEmpty) {
        throw Exception('The active shop needs to finish its business setup');
      }

      total = (subtotal - request.discount + request.tax)
          .clamp(0, double.infinity)
          .toDouble();
      paid = request.paidAmount.clamp(0, total).toDouble();
      balance = (total - paid).abs() < 0.0000001 ? 0.0 : total - paid;
      paymentStatus = balance <= 0 ? 'paid' : (paid > 0 ? 'partial' : 'unpaid');

      final purchaseData = {
        'purchase_number': purchaseNumber,
        'business_id': resolvedBusinessId,
        'shop_id': request.shopId,
        'items': purchaseItems.map((item) => item.toMap()).toList(),
        'item_count': purchaseItems.length,
        'quantity_received': request.items.fold<double>(
          0,
          (acc, item) => acc + item.quantity,
        ),
        'subtotal': subtotal,
        'discount': request.discount,
        'tax': request.tax,
        'total_amount': total,
        'paid_amount': paid,
        'balance_due': balance,
        'payment_method': request.paymentMethod,
        'payment_status': paymentStatus,
        'payments': paid <= 0
            ? <Map<String, dynamic>>[]
            : [
                {
                  'amount': paid,
                  'method': request.paymentMethod,
                  'recorded_by': userId,
                  'recorded_at': createdTs,
                },
              ],
        'status': 'posted',
        'idempotency_key': request.idempotencyKey ?? purchaseRef.id,
        'supplier_name': _clean(request.supplierName),
        'supplier_phone': _clean(request.supplierPhone),
        'note': _clean(request.note),
        'created_by': userId,
        'created_at': createdTs,
        'updated_at': createdTs,
        'synced_at': FieldValue.serverTimestamp(),
      };
      batch.set(purchaseRef, purchaseData);
    });

    return PurchaseModel(
      id: purchaseRef.id,
      purchaseNumber: purchaseNumber,
      businessId: resolvedBusinessId,
      shopId: request.shopId,
      items: purchaseItems,
      subtotal: subtotal,
      discount: request.discount,
      tax: request.tax,
      totalAmount: total.toDouble(),
      paidAmount: paid,
      balanceDue: balance,
      paymentMethod: request.paymentMethod,
      paymentStatus: paymentStatus,
      status: 'posted',
      supplierName: _clean(request.supplierName),
      supplierPhone: _clean(request.supplierPhone),
      note: _clean(request.note),
      createdBy: userId,
      createdAt: createdAt,
      payments: paid <= 0
          ? const []
          : [
              PurchasePaymentEntity(
                amount: paid,
                method: request.paymentMethod,
                recordedBy: userId,
                recordedAt: createdAt,
              ),
            ],
    );
  }

  @override
  Future<void> recordPayment({
    required String purchaseId,
    required double amount,
    required String method,
  }) async {
    if (!await connectivity.isOnline) {
      throw Exception('Connect to the internet before recording a payment');
    }
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (!amount.isFinite || amount <= 0) {
      throw Exception('Payment amount must be greater than zero');
    }

    final purchaseRef = _purchases.doc(purchaseId);
    await firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(purchaseRef);
      if (!snapshot.exists) throw Exception('Purchase not found');
      final purchase = snapshot.data()!;
      if (![
        'posted',
        'completed',
        'partially_returned',
      ].contains(purchase['status'])) {
        throw Exception('Payments can only be added to posted purchases');
      }
      final total = (purchase['total_amount'] as num?)?.toDouble() ?? 0;
      final paidBefore = (purchase['paid_amount'] as num?)?.toDouble() ?? 0;
      final paidAfter = paidBefore + amount;
      if (paidAfter > total + 0.0000001) {
        final balance = total - paidBefore;
        throw Exception(
          'Payment cannot exceed the balance of ${balance.toStringAsFixed(2)}',
        );
      }
      final balanceAfter = (total - paidAfter).abs() < 0.0000001
          ? 0.0
          : total - paidAfter;

      transaction.update(purchaseRef, {
        'paid_amount': paidAfter,
        'balance_due': balanceAfter,
        'payment_status': balanceAfter == 0 ? 'paid' : 'partial',
        'payments': FieldValue.arrayUnion([
          {
            'amount': amount,
            'method': method,
            'recorded_by': userId,
            'recorded_at': Timestamp.now(),
          },
        ]),
        'updated_at': nowTs(),
      });
    });
  }

  @override
  Future<void> voidPurchase({
    required String purchaseId,
    required String reason,
  }) async {
    if (!await connectivity.isOnline) {
      throw Exception('Connect to the internet before voiding a purchase');
    }
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (reason.trim().isEmpty) throw Exception('Void reason is required');
    final purchaseRef = _purchases.doc(purchaseId);
    final snapshot = await purchaseRef.get(
      const GetOptions(source: Source.server),
    );
    if (!snapshot.exists) throw Exception('Purchase not found');
    final data = snapshot.data()!;
    final status = data['status'] as String? ?? 'posted';
    if (!['posted', 'completed'].contains(status)) {
      throw Exception('Only an unchanged posted purchase can be voided');
    }
    final items = (data['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(PurchaseItemModel.fromMap)
        .toList();
    final productRefs = {
      for (final item in items) item.productId: _products.doc(item.productId),
    };
    await firestore.runTransaction((transaction) async {
      final freshPurchase = await transaction.get(purchaseRef);
      final freshStatus =
          freshPurchase.data()?['status'] as String? ?? 'posted';
      if (!['posted', 'completed'].contains(freshStatus)) {
        throw Exception('Purchase has already been changed');
      }
      final timestamp = nowTs();
      for (final item in items) {
        final productRef = productRefs[item.productId]!;
        final productSnapshot = await transaction.get(productRef);
        if (!productSnapshot.exists) throw Exception('Product not found');
        final product = productSnapshot.data()!;
        final before = _number(product['current_stock']);
        if (before + 0.0000001 < item.quantity) {
          throw Exception(
            '${item.productName} no longer has enough stock to void this purchase',
          );
        }
        final cost = _number(product['purchase_price']);
        final valueBefore =
            (product['inventory_value'] as num?)?.toDouble() ?? before * cost;
        final after = before - item.quantity;
        final valueAfter = (valueBefore - item.quantity * cost)
            .clamp(0, double.infinity)
            .toDouble();
        final minStock = _number(product['min_stock_level']);
        transaction.update(productRef, {
          'current_stock': after,
          'inventory_value': valueAfter,
          'is_low_stock': after > 0 && after <= minStock,
          'is_out_of_stock': after <= 0,
          'updated_at': timestamp,
        });
        transaction.set(_movements.doc(), {
          'business_id': data['business_id'],
          'shop_id': data['shop_id'],
          'product_id': item.productId,
          'purchase_id': purchaseId,
          'type': 'purchase_void',
          'quantity_delta': -item.quantity,
          'quantity_before': before,
          'quantity_after': after,
          'unit_cost': cost,
          'inventory_value_before': valueBefore,
          'inventory_value_after': valueAfter,
          'reason': reason.trim(),
          'created_by': userId,
          'created_at': timestamp,
        });
      }
      transaction.update(purchaseRef, {
        'status': 'voided',
        'void_reason': reason.trim(),
        'voided_by': userId,
        'voided_at': timestamp,
        'updated_at': timestamp,
      });
    });
  }

  @override
  Future<void> returnPurchase({
    required String purchaseId,
    required List<PurchaseReturnLine> lines,
    required String reason,
  }) async {
    if (!await connectivity.isOnline) {
      throw Exception('Connect to the internet before posting a return');
    }
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (lines.isEmpty) throw Exception('Add at least one return item');
    if (reason.trim().isEmpty) throw Exception('Return reason is required');
    final purchaseRef = _purchases.doc(purchaseId);
    final returnRef = firestore.collection('purchase_returns').doc();
    await firestore.runTransaction((transaction) async {
      final purchaseSnapshot = await transaction.get(purchaseRef);
      if (!purchaseSnapshot.exists) throw Exception('Purchase not found');
      final purchase = purchaseSnapshot.data()!;
      final status = purchase['status'] as String? ?? 'posted';
      if (!['posted', 'completed', 'partially_returned'].contains(status)) {
        throw Exception('This purchase cannot be returned');
      }
      final items = (purchase['items'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(PurchaseItemModel.fromMap)
          .toList();
      final alreadyReturned = Map<String, dynamic>.from(
        purchase['returned_quantities'] as Map? ?? const {},
      );
      final timestamp = nowTs();
      final returnItems = <Map<String, dynamic>>[];
      for (final line in lines) {
        if (!line.quantity.isFinite || line.quantity <= 0) {
          throw Exception('Return quantity must be greater than zero');
        }
        final item = items.firstWhere(
          (candidate) => candidate.productId == line.productId,
          orElse: () => throw Exception('Purchase item not found'),
        );
        final returnedBefore = _number(alreadyReturned[line.productId]);
        if (returnedBefore + line.quantity > item.quantity + 0.0000001) {
          throw Exception('Return exceeds purchased quantity');
        }
        final productRef = _products.doc(line.productId);
        final productSnapshot = await transaction.get(productRef);
        if (!productSnapshot.exists) throw Exception('Product not found');
        final product = productSnapshot.data()!;
        final before = _number(product['current_stock']);
        if (before + 0.0000001 < line.quantity) {
          throw Exception('${item.productName} has insufficient stock');
        }
        final cost = _number(product['purchase_price']);
        final valueBefore =
            (product['inventory_value'] as num?)?.toDouble() ?? before * cost;
        final after = before - line.quantity;
        final valueAfter = (valueBefore - line.quantity * cost)
            .clamp(0, double.infinity)
            .toDouble();
        final minStock = _number(product['min_stock_level']);
        transaction.update(productRef, {
          'current_stock': after,
          'inventory_value': valueAfter,
          'is_low_stock': after > 0 && after <= minStock,
          'is_out_of_stock': after <= 0,
          'updated_at': timestamp,
        });
        alreadyReturned[line.productId] = returnedBefore + line.quantity;
        returnItems.add({
          'product_id': line.productId,
          'product_name': item.productName,
          'quantity': line.quantity,
          'original_unit_cost': item.unitCost,
          'inventory_unit_cost': cost,
        });
        transaction.set(_movements.doc(), {
          'business_id': purchase['business_id'],
          'shop_id': purchase['shop_id'],
          'product_id': line.productId,
          'purchase_id': purchaseId,
          'return_id': returnRef.id,
          'type': 'purchase_return',
          'quantity_delta': -line.quantity,
          'quantity_before': before,
          'quantity_after': after,
          'unit_cost': cost,
          'inventory_value_before': valueBefore,
          'inventory_value_after': valueAfter,
          'reason': reason.trim(),
          'created_by': userId,
          'created_at': timestamp,
        });
      }
      final fullyReturned = items.every(
        (item) =>
            _number(alreadyReturned[item.productId]) + 0.0000001 >=
            item.quantity,
      );
      transaction.set(returnRef, {
        'business_id': purchase['business_id'],
        'shop_id': purchase['shop_id'],
        'purchase_id': purchaseId,
        'items': returnItems,
        'reason': reason.trim(),
        'status': 'posted',
        'created_by': userId,
        'created_at': timestamp,
      });
      transaction.update(purchaseRef, {
        'returned_quantities': alreadyReturned,
        'status': fullyReturned ? 'returned' : 'partially_returned',
        'updated_at': timestamp,
      });
    });
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }

  String? _cleanDocumentId(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    if (trimmed.contains('/')) {
      throw Exception(
        'Purchase draft reference is invalid. Please save again.',
      );
    }
    return trimmed;
  }

  String _shortId(String value, int length) {
    final clean = value.trim();
    if (clean.isEmpty) return 'NEW';
    return clean
        .substring(0, clean.length < length ? clean.length : length)
        .toUpperCase();
  }

  void _validateLineInput(PurchaseLineInput item) {
    if (item.productId.trim().isEmpty || item.productId.contains('/')) {
      throw Exception('One purchase item has an invalid product reference');
    }
    if (!item.quantity.isFinite || item.quantity <= 0) {
      throw Exception('${item.productName} needs a valid quantity');
    }
    if (!item.unitCost.isFinite || item.unitCost <= 0) {
      throw Exception('${item.productName} needs a valid purchase cost');
    }
  }
}

double _number(Object? value) => (value as num?)?.toDouble() ?? 0;

int _firestoreLimit(int requested) => requested.clamp(1, 1000).toInt();
