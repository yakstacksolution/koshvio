import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/pagination/paginated.dart';
import '../../../../core/network/connectivity_service.dart';
import '../../../../core/utils/clock.dart';
import '../../../inventory/domain/services/inventory_costing.dart';
import '../../domain/entities/sale_entity.dart';
import '../../domain/services/sale_calculator.dart';
import '../models/sale_model.dart';

abstract class SalesRemoteDataSource {
  Future<PageResult<SaleModel>> getSales(String shopId, {PageQuery page});
  Future<SaleModel> createSale(CreateSaleRequest request);
  Future<void> recordPayment({
    required String saleId,
    required double amount,
    required String method,
  });
  Future<void> voidSale(String saleId);
}

class SalesRemoteDataSourceImpl implements SalesRemoteDataSource {
  SalesRemoteDataSourceImpl({
    required this.firestore,
    required this.auth,
    required this.connectivity,
  });

  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final ConnectivityService connectivity;

  CollectionReference<Map<String, dynamic>> get _sales =>
      firestore.collection('sales');
  CollectionReference<Map<String, dynamic>> get _products =>
      firestore.collection('products');
  CollectionReference<Map<String, dynamic>> get _movements =>
      firestore.collection('stock_movements');

  @override
  Future<PageResult<SaleModel>> getSales(
    String shopId, {
    PageQuery page = const PageQuery(),
  }) async {
    final snapshot = await _sales.where('shop_id', isEqualTo: shopId).get();
    final docs = _sortNewestFirst(snapshot.docs);
    final pageDocs = _slicePage(docs, page);
    final sales = pageDocs
        .map((doc) => SaleModel.fromFirestore(doc.data(), doc.id))
        .toList();

    return PageResult(
      items: sales,
      cursor: pageDocs.isNotEmpty ? pageDocs.last : page.startAfter,
      hasMore: _hasMore(docs, pageDocs),
    );
  }

  @override
  Future<SaleModel> createSale(CreateSaleRequest request) async {
    if (!await connectivity.isOnline) {
      throw Exception('Connect to the internet before posting a sale');
    }
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    if (request.items.isEmpty) throw Exception('Add at least one product');
    if (request.items.map((item) => item.productId).toSet().length !=
        request.items.length) {
      throw Exception('A product can only appear once in a sale');
    }

    final saleRef = _sales.doc();
    final saleNumber =
        'SALE-${DateTime.now().millisecondsSinceEpoch}-${saleRef.id.substring(0, 4).toUpperCase()}';
    final createdAt = DateTime.now();
    final createdTs = nowTs();
    late SaleModel createdSale;

    // Offline-safe: read the affected products (served from cache when the
    // device is offline), compute stock locally, then queue every write in a
    // single batch. batch.commit() updates the local cache immediately and
    // flushes to the server atomically on reconnect; we do not await it because
    // offline that Future never completes until sync.
    final productSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    for (final item in request.items) {
      productSnapshots[item.productId] = await _products
          .doc(item.productId)
          .get();
    }

    final batch = firestore.batch();
    {
      var resolvedBusinessId = request.businessId.trim();
      final stockResults = <String, InventorySaleCost>{};
      final calculationInputs = <SaleCalculationInput>[];
      for (final item in request.items) {
        final snapshot = productSnapshots[item.productId]!;
        if (!snapshot.exists) {
          throw Exception('${item.productName} no longer exists');
        }
        final product = snapshot.data()!;
        if (product['shop_id'] != request.shopId) {
          throw Exception('Product does not belong to the active shop');
        }
        final productBusinessId = (product['business_id'] as String? ?? '')
            .trim();
        if (resolvedBusinessId.isEmpty) {
          resolvedBusinessId = productBusinessId;
        }
        if (product['archived'] as bool? ?? false) {
          throw Exception('${item.productName} is archived');
        }

        final stockBefore = (product['current_stock'] as num?)?.toDouble() ?? 0;
        final averageCost =
            (product['purchase_price'] as num?)?.toDouble() ?? 0;
        final inventoryValue =
            (product['inventory_value'] as num?)?.toDouble() ??
            (stockBefore * averageCost);
        final stockResult = InventoryCosting.sell(
          currentQuantity: stockBefore,
          currentAverageUnitCost: averageCost,
          currentInventoryValue: inventoryValue,
          soldQuantity: item.quantity,
          sellingUnitPrice: item.unitSellingPrice,
        );
        stockResults[item.productId] = stockResult;
        calculationInputs.add(
          SaleCalculationInput(
            quantity: item.quantity,
            unitSellingPrice: item.unitSellingPrice,
            unitCost: averageCost,
          ),
        );
      }
      if (resolvedBusinessId.isEmpty) {
        throw Exception('The active shop needs to finish its business setup');
      }

      final calculation = SaleCalculator.calculate(
        lines: calculationInputs,
        discount: request.discount,
        tax: request.tax,
        paidAmount: request.paidAmount,
      );

      final saleItems = <SaleItemModel>[];
      for (var index = 0; index < request.items.length; index++) {
        final input = request.items[index];
        final product = productSnapshots[input.productId]!.data()!;
        final stockResult = stockResults[input.productId]!;
        final line = calculation.lines[index];
        final stockBefore = (product['current_stock'] as num?)?.toDouble() ?? 0;
        final inventoryValueBefore =
            (product['inventory_value'] as num?)?.toDouble() ??
            (stockBefore * stockResult.averageUnitCost);
        final minStock = (product['min_stock_level'] as num?)?.toDouble() ?? 0;

        batch.update(_products.doc(input.productId), {
          if (resolvedBusinessId.isNotEmpty &&
              product['business_id'] != resolvedBusinessId)
            'business_id': resolvedBusinessId,
          'current_stock': stockResult.quantity,
          'inventory_value': stockResult.inventoryValue,
          'is_low_stock':
              stockResult.quantity > 0 && stockResult.quantity <= minStock,
          'is_out_of_stock': stockResult.quantity <= 0,
          'updated_at': createdTs,
        });

        final movementRef = _movements.doc();
        batch.set(movementRef, {
          'business_id': resolvedBusinessId,
          'shop_id': request.shopId,
          'product_id': input.productId,
          'sale_id': saleRef.id,
          'type': 'sale',
          'quantity_delta': -input.quantity,
          'quantity_before': stockBefore,
          'quantity_after': stockResult.quantity,
          'unit_cost': stockResult.averageUnitCost,
          'unit_selling_price': input.unitSellingPrice,
          'average_cost_before': stockResult.averageUnitCost,
          'average_cost_after': stockResult.averageUnitCost,
          'inventory_value_before': inventoryValueBefore,
          'inventory_value_after': stockResult.inventoryValue,
          'cost_of_goods_sold': line.costOfGoodsSold,
          'revenue': line.netSales,
          'gross_profit': line.grossProfit,
          'created_by': userId,
          'created_at': createdTs,
        });

        saleItems.add(
          SaleItemModel(
            productId: input.productId,
            productName: input.productName,
            sku: input.sku,
            categoryId: input.categoryId,
            categoryName: input.categoryName,
            quantity: input.quantity,
            unitSellingPrice: input.unitSellingPrice,
            unitCost: stockResult.averageUnitCost,
            grossSales: line.grossSales,
            discount: line.discount,
            netSales: line.netSales,
            costOfGoodsSold: line.costOfGoodsSold,
            grossProfit: line.grossProfit,
          ),
        );
      }

      final saleData = {
        'sale_number': saleNumber,
        'business_id': resolvedBusinessId,
        'shop_id': request.shopId,
        'items': saleItems.map((item) => item.toMap()).toList(),
        'item_count': saleItems.length,
        'quantity_sold': request.items.fold<double>(
          0,
          (total, item) => total + item.quantity,
        ),
        'subtotal': calculation.subtotal,
        'discount': calculation.discount,
        'net_sales': calculation.netSales,
        'tax': calculation.tax,
        'total_amount': calculation.totalAmount,
        'cost_of_goods_sold': calculation.costOfGoodsSold,
        'gross_profit': calculation.grossProfit,
        'paid_amount': calculation.paidAmount,
        'balance_due': calculation.balanceDue,
        'payment_method': request.paymentMethod,
        'payment_status': calculation.paymentStatus,
        'status': 'completed',
        'customer_name': _clean(request.customerName),
        'customer_phone': _clean(request.customerPhone),
        'note': _clean(request.note),
        'created_by': userId,
        'created_at': createdTs,
        'updated_at': createdTs,
        'synced_at': FieldValue.serverTimestamp(),
      };
      batch.set(saleRef, saleData);

      createdSale = SaleModel(
        id: saleRef.id,
        saleNumber: saleNumber,
        businessId: resolvedBusinessId,
        shopId: request.shopId,
        items: saleItems,
        subtotal: calculation.subtotal,
        discount: calculation.discount,
        netSales: calculation.netSales,
        tax: calculation.tax,
        totalAmount: calculation.totalAmount,
        costOfGoodsSold: calculation.costOfGoodsSold,
        grossProfit: calculation.grossProfit,
        paidAmount: calculation.paidAmount,
        balanceDue: calculation.balanceDue,
        paymentMethod: request.paymentMethod,
        paymentStatus: calculation.paymentStatus,
        status: 'completed',
        customerName: _clean(request.customerName),
        customerPhone: _clean(request.customerPhone),
        note: _clean(request.note),
        createdBy: userId,
        createdAt: createdAt,
      );
    }

    // Fire-and-forget: offline this never completes until reconnect, so we must
    // not await it. The local cache already reflects the batch synchronously.
    unawaited(batch.commit());

    return createdSale;
  }

  @override
  Future<void> recordPayment({
    required String saleId,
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

    // Offline-safe: read the sale from cache, validate locally, then queue a
    // single-doc update (arrayUnion queues offline fine). Not awaited — see
    // createSale.
    final saleRef = _sales.doc(saleId);
    final snapshot = await saleRef.get();
    if (!snapshot.exists) throw Exception('Sale not found');
    final sale = snapshot.data()!;
    if (sale['status'] == 'voided') {
      throw Exception('Payments cannot be added to a voided sale');
    }
    final total = (sale['total_amount'] as num?)?.toDouble() ?? 0;
    final paidBefore = (sale['paid_amount'] as num?)?.toDouble() ?? 0;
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

    unawaited(
      saleRef.update({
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
      }),
    );
  }

  @override
  Future<void> voidSale(String saleId) async {
    if (!await connectivity.isOnline) {
      throw Exception('Connect to the internet before voiding a sale');
    }
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');
    final saleRef = _sales.doc(saleId);
    final voidedTs = nowTs();

    // Offline-safe: read sale + products from cache, then batch the reversals.
    final saleSnapshot = await saleRef.get();
    if (!saleSnapshot.exists) throw Exception('Sale not found');
    final sale = saleSnapshot.data()!;
    if (sale['status'] == 'voided') throw Exception('Sale is already voided');

    final items = (sale['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .map(SaleItemModel.fromMap)
        .toList();
    final productSnapshots = <String, DocumentSnapshot<Map<String, dynamic>>>{};
    for (final item in items) {
      productSnapshots[item.productId] = await _products
          .doc(item.productId)
          .get();
    }

    final batch = firestore.batch();
    {
      for (final item in items) {
        final snapshot = productSnapshots[item.productId]!;
        if (!snapshot.exists) {
          throw Exception('${item.productName} no longer exists');
        }
        final product = snapshot.data()!;
        final quantityBefore =
            (product['current_stock'] as num?)?.toDouble() ?? 0;
        final averageCostBefore =
            (product['purchase_price'] as num?)?.toDouble() ?? 0;
        final inventoryValueBefore =
            (product['inventory_value'] as num?)?.toDouble() ??
            (quantityBefore * averageCostBefore);
        final restored = InventoryCosting.restock(
          currentQuantity: quantityBefore,
          currentAverageUnitCost: averageCostBefore,
          currentInventoryValue: inventoryValueBefore,
          addedQuantity: item.quantity,
          addedUnitCost: item.unitCost,
        );
        final minStock = (product['min_stock_level'] as num?)?.toDouble() ?? 0;

        batch.update(_products.doc(item.productId), {
          'current_stock': restored.quantity,
          'purchase_price': restored.averageUnitCost,
          'inventory_value': restored.inventoryValue,
          'is_low_stock':
              restored.quantity > 0 && restored.quantity <= minStock,
          'is_out_of_stock': false,
          'updated_at': voidedTs,
        });
        batch.set(_movements.doc(), {
          'business_id': sale['business_id'],
          'shop_id': sale['shop_id'],
          'product_id': item.productId,
          'sale_id': saleId,
          'type': 'sale_void',
          'quantity_delta': item.quantity,
          'quantity_before': quantityBefore,
          'quantity_after': restored.quantity,
          'unit_cost': item.unitCost,
          'average_cost_before': averageCostBefore,
          'average_cost_after': restored.averageUnitCost,
          'inventory_value_before': inventoryValueBefore,
          'inventory_value_after': restored.inventoryValue,
          'cost_of_goods_sold': -item.costOfGoodsSold,
          'revenue': -item.netSales,
          'gross_profit': -item.grossProfit,
          'created_by': userId,
          'created_at': voidedTs,
        });
      }

      batch.update(saleRef, {
        'status': 'voided',
        'voided_by': userId,
        'voided_at': voidedTs,
        'updated_at': voidedTs,
      });
    }

    unawaited(batch.commit());
  }

  String? _clean(String? value) {
    final trimmed = value?.trim();
    return trimmed == null || trimmed.isEmpty ? null : trimmed;
  }
}

List<QueryDocumentSnapshot<Map<String, dynamic>>> _sortNewestFirst(
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
) {
  return List<QueryDocumentSnapshot<Map<String, dynamic>>>.of(docs)
    ..sort((a, b) {
      final createdCompare = _createdAt(b).compareTo(_createdAt(a));
      if (createdCompare != 0) return createdCompare;
      return b.id.compareTo(a.id);
    });
}

List<QueryDocumentSnapshot<Map<String, dynamic>>> _slicePage(
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  PageQuery page,
) {
  final cursorId = page.startAfter?.id;
  final startIndex = cursorId == null
      ? 0
      : docs.indexWhere((doc) => doc.id == cursorId) + 1;
  final safeStart = startIndex < 0 ? 0 : startIndex;
  final end = (safeStart + page.limit).clamp(0, docs.length);
  return docs.sublist(safeStart, end);
}

bool _hasMore(
  List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  List<QueryDocumentSnapshot<Map<String, dynamic>>> pageDocs,
) {
  if (pageDocs.isEmpty) return false;
  return docs.last.id != pageDocs.last.id;
}

DateTime _createdAt(QueryDocumentSnapshot<Map<String, dynamic>> doc) {
  final raw = doc.data()['created_at'];
  if (raw is Timestamp) return raw.toDate();
  if (raw is DateTime) return raw;
  if (raw is String) return DateTime.tryParse(raw) ?? DateTime(0);
  return DateTime(0);
}
