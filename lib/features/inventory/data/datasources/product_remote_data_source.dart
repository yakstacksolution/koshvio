import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/services/cloudinary_service.dart';
import '../../domain/entities/product_entity.dart';
import '../../domain/services/inventory_costing.dart';
import '../models/product_model.dart';

abstract class ProductRemoteDataSource {
  Future<List<ProductModel>> getProducts(ProductFilter filter);
  Future<ProductModel> getProduct(String productId);
  Future<ProductModel> addProduct(ProductEntity product, {File? image});
  Future<void> editProduct(
    String productId,
    Map<String, dynamic> data, {
    File? image,
  });
  Future<void> restockProduct({
    required String productId,
    required double quantity,
    required double unitCost,
    String? note,
  });
  Future<void> sellProduct({
    required String productId,
    required double quantity,
    required double unitSellingPrice,
    String? note,
  });
  Future<void> archiveProduct(String productId);
  Future<void> restoreProduct(String productId);
  Future<bool> isSkuUnique(String shopId, String sku, {String? excludeId});
  Future<String> generateSku(String shopId, String? prefix);
}

class ProductRemoteDataSourceImpl implements ProductRemoteDataSource {
  final FirebaseFirestore firestore;
  final FirebaseAuth auth;
  final CloudinaryService cloudinary;

  ProductRemoteDataSourceImpl({
    required this.firestore,
    required this.auth,
    required this.cloudinary,
  });

  CollectionReference<Map<String, dynamic>> get _col =>
      firestore.collection('products');

  @override
  Future<List<ProductModel>> getProducts(ProductFilter filter) async {
    Query<Map<String, dynamic>> query = _col.where(
      'shop_id',
      isEqualTo: filter.shopId,
    );

    if (!filter.includeArchived) {
      query = query.where('archived', isEqualTo: false);
    }
    if (filter.categoryId != null) {
      query = query.where('category_id', isEqualTo: filter.categoryId);
    }

    final snap = await query.get();
    var products = snap.docs
        .map((d) => ProductModel.fromFirestore(d.data(), d.id))
        .toList();

    // Client-side search + stock filter (fine for SMB catalog sizes).
    final text = filter.searchText?.trim().toLowerCase();
    if (text != null && text.isNotEmpty) {
      products = products.where((p) {
        return p.name.toLowerCase().contains(text) ||
            p.sku.toLowerCase().contains(text) ||
            (p.barcode?.toLowerCase().contains(text) ?? false);
      }).toList();
    }

    switch (filter.stockFilter) {
      case ProductStockFilter.low:
        products = products
            .where((p) => p.stockStatus == StockStatus.low)
            .toList();
        break;
      case ProductStockFilter.outOfStock:
        products = products
            .where((p) => p.stockStatus == StockStatus.outOfStock)
            .toList();
        break;
      case ProductStockFilter.inStock:
        products = products
            .where((p) => p.stockStatus == StockStatus.inStock)
            .toList();
        break;
      case ProductStockFilter.all:
        break;
    }

    products.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return products;
  }

  @override
  Future<ProductModel> getProduct(String productId) async {
    final doc = await _col.doc(productId).get();
    if (!doc.exists) throw Exception('Product not found');
    return ProductModel.fromFirestore(doc.data()!, doc.id);
  }

  @override
  Future<ProductModel> addProduct(ProductEntity product, {File? image}) async {
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');

    // Enforce unique SKU per shop.
    if (!await isSkuUnique(product.shopId, product.sku)) {
      throw Exception('A product with this SKU already exists');
    }

    String? imageUrl = product.imageUrl;
    if (image != null) {
      final result = await cloudinary.uploadImage(
        image.path,
        folder: 'shops/${product.shopId}/products',
      );
      imageUrl = result.secureUrl;
    }

    final ref = _col.doc();
    final openingInventoryValue = product.openingStock * product.purchasePrice;
    final model = ProductModel(
      id: ref.id,
      businessId: product.businessId,
      shopId: product.shopId,
      name: product.name,
      sku: product.sku,
      barcode: product.barcode,
      categoryId: product.categoryId,
      brand: product.brand,
      unitId: product.unitId,
      imageUrl: imageUrl,
      purchasePrice: product.purchasePrice,
      sellingPrice: product.sellingPrice,
      openingStock: product.openingStock,
      currentStock: product.openingStock, // opening balance
      inventoryValue: openingInventoryValue,
      minStockLevel: product.minStockLevel,
      taxable: product.taxable,
      tracksBatches: product.tracksBatches,
      status: product.status,
      createdBy: userId,
      createdAt: DateTime.now(),
    );

    final batch = firestore.batch();
    batch.set(ref, {
      ...model.toFirestore(),
      'created_at': FieldValue.serverTimestamp(),
      'updated_at': FieldValue.serverTimestamp(),
    });
    if (product.categoryId != null) {
      batch.update(firestore.collection('categories').doc(product.categoryId), {
        'product_count': FieldValue.increment(1),
      });
    }
    if (product.openingStock > 0) {
      final movementRef = firestore.collection('stock_movements').doc();
      batch.set(movementRef, {
        'business_id': product.businessId,
        'shop_id': product.shopId,
        'product_id': ref.id,
        'type': 'opening_stock',
        'quantity_delta': product.openingStock,
        'quantity_before': 0,
        'quantity_after': product.openingStock,
        'unit_cost': product.purchasePrice,
        'average_cost_before': 0,
        'average_cost_after': product.purchasePrice,
        'inventory_value_before': 0,
        'inventory_value_after': openingInventoryValue,
        'cost_of_goods_sold': 0,
        'revenue': 0,
        'gross_profit': 0,
        'note': 'Opening stock',
        'created_by': userId,
        'created_at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();

    return model;
  }

  @override
  Future<void> restockProduct({
    required String productId,
    required double quantity,
    required double unitCost,
    String? note,
  }) async {
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');

    final productRef = _col.doc(productId);
    final movementRef = firestore.collection('stock_movements').doc();

    await firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(productRef);
      if (!snapshot.exists) throw Exception('Product not found');

      final data = snapshot.data()!;
      if (data['archived'] as bool? ?? false) {
        throw Exception('Archived products cannot be restocked');
      }

      final quantityBefore = (data['current_stock'] as num?)?.toDouble() ?? 0;
      final averageCostBefore =
          (data['purchase_price'] as num?)?.toDouble() ?? 0;
      final inventoryValueBefore =
          (data['inventory_value'] as num?)?.toDouble() ??
          (quantityBefore * averageCostBefore);
      final result = InventoryCosting.restock(
        currentQuantity: quantityBefore,
        currentAverageUnitCost: averageCostBefore,
        currentInventoryValue: inventoryValueBefore,
        addedQuantity: quantity,
        addedUnitCost: unitCost,
      );

      transaction.update(productRef, {
        'current_stock': result.quantity,
        'purchase_price': result.averageUnitCost,
        'last_purchase_price': unitCost,
        'inventory_value': result.inventoryValue,
        'is_low_stock':
            result.quantity > 0 &&
            result.quantity <=
                ((data['min_stock_level'] as num?)?.toDouble() ?? 0),
        'is_out_of_stock': false,
        'updated_at': FieldValue.serverTimestamp(),
      });
      transaction.set(movementRef, {
        'business_id': data['business_id'],
        'shop_id': data['shop_id'],
        'product_id': productId,
        'type': 'purchase',
        'quantity_delta': quantity,
        'quantity_before': quantityBefore,
        'quantity_after': result.quantity,
        'unit_cost': unitCost,
        'average_cost_before': averageCostBefore,
        'average_cost_after': result.averageUnitCost,
        'inventory_value_before': inventoryValueBefore,
        'inventory_value_after': result.inventoryValue,
        'cost_of_goods_sold': 0,
        'revenue': 0,
        'gross_profit': 0,
        'note': _cleanNote(note),
        'created_by': userId,
        'created_at': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> sellProduct({
    required String productId,
    required double quantity,
    required double unitSellingPrice,
    String? note,
  }) async {
    final userId = auth.currentUser?.uid;
    if (userId == null) throw Exception('Please log in first');

    final productRef = _col.doc(productId);
    final movementRef = firestore.collection('stock_movements').doc();

    await firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(productRef);
      if (!snapshot.exists) throw Exception('Product not found');

      final data = snapshot.data()!;
      if (data['archived'] as bool? ?? false) {
        throw Exception('Archived products cannot be sold');
      }

      final quantityBefore = (data['current_stock'] as num?)?.toDouble() ?? 0;
      final averageCostBefore =
          (data['purchase_price'] as num?)?.toDouble() ?? 0;
      final inventoryValueBefore =
          (data['inventory_value'] as num?)?.toDouble() ??
          (quantityBefore * averageCostBefore);
      final result = InventoryCosting.sell(
        currentQuantity: quantityBefore,
        currentAverageUnitCost: averageCostBefore,
        currentInventoryValue: inventoryValueBefore,
        soldQuantity: quantity,
        sellingUnitPrice: unitSellingPrice,
      );
      final minStockLevel = (data['min_stock_level'] as num?)?.toDouble() ?? 0;

      transaction.update(productRef, {
        'current_stock': result.quantity,
        'inventory_value': result.inventoryValue,
        'is_low_stock': result.quantity > 0 && result.quantity <= minStockLevel,
        'is_out_of_stock': result.quantity <= 0,
        'updated_at': FieldValue.serverTimestamp(),
      });
      transaction.set(movementRef, {
        'business_id': data['business_id'],
        'shop_id': data['shop_id'],
        'product_id': productId,
        'type': 'sale',
        'quantity_delta': -quantity,
        'quantity_before': quantityBefore,
        'quantity_after': result.quantity,
        'unit_cost': averageCostBefore,
        'unit_selling_price': unitSellingPrice,
        'average_cost_before': averageCostBefore,
        'average_cost_after': result.averageUnitCost,
        'inventory_value_before': inventoryValueBefore,
        'inventory_value_after': result.inventoryValue,
        'cost_of_goods_sold': result.costOfGoodsSold,
        'revenue': result.revenue,
        'gross_profit': result.grossProfit,
        'note': _cleanNote(note),
        'created_by': userId,
        'created_at': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Future<void> editProduct(
    String productId,
    Map<String, dynamic> data, {
    File? image,
  }) async {
    final before = await _col.doc(productId).get();
    if (!before.exists) throw Exception('Product not found');
    final beforeData = before.data()!;

    // SKU uniqueness when changed.
    if (data['sku'] != null && data['sku'] != beforeData['sku']) {
      final ok = await isSkuUnique(
        beforeData['shop_id'] as String,
        data['sku'] as String,
        excludeId: productId,
      );
      if (!ok) throw Exception('A product with this SKU already exists');
    }

    if (image != null) {
      final result = await cloudinary.uploadImage(
        image.path,
        folder: 'shops/${beforeData['shop_id']}/products',
      );
      data['image_url'] = result.secureUrl;
    }

    if (data.containsKey('name')) {
      data['name_lower'] = (data['name'] as String).toLowerCase();
    }

    final batch = firestore.batch();
    batch.update(_col.doc(productId), {
      ...data,
      'updated_at': FieldValue.serverTimestamp(),
    });

    // Keep category product counts correct when category changes.
    if (data.containsKey('category_id')) {
      final oldCat = beforeData['category_id'] as String?;
      final newCat = data['category_id'] as String?;
      if (oldCat != newCat) {
        if (oldCat != null) {
          batch.update(firestore.collection('categories').doc(oldCat), {
            'product_count': FieldValue.increment(-1),
          });
        }
        if (newCat != null) {
          batch.update(firestore.collection('categories').doc(newCat), {
            'product_count': FieldValue.increment(1),
          });
        }
      }
    }
    await batch.commit();
  }

  String? _cleanNote(String? note) {
    final value = note?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  @override
  Future<void> archiveProduct(String productId) async {
    final doc = await _col.doc(productId).get();
    if (!doc.exists) throw Exception('Product not found');
    final catId = doc.data()!['category_id'] as String?;

    final batch = firestore.batch();
    batch.update(_col.doc(productId), {
      'archived': true,
      'status': 'inactive',
      'updated_at': FieldValue.serverTimestamp(),
    });
    if (catId != null) {
      batch.update(firestore.collection('categories').doc(catId), {
        'product_count': FieldValue.increment(-1),
      });
    }
    await batch.commit();
  }

  @override
  Future<void> restoreProduct(String productId) async {
    final doc = await _col.doc(productId).get();
    if (!doc.exists) throw Exception('Product not found');
    final catId = doc.data()!['category_id'] as String?;

    final batch = firestore.batch();
    batch.update(_col.doc(productId), {
      'archived': false,
      'status': 'active',
      'updated_at': FieldValue.serverTimestamp(),
    });
    if (catId != null) {
      batch.update(firestore.collection('categories').doc(catId), {
        'product_count': FieldValue.increment(1),
      });
    }
    await batch.commit();
  }

  @override
  Future<bool> isSkuUnique(
    String shopId,
    String sku, {
    String? excludeId,
  }) async {
    final snap = await _col
        .where('shop_id', isEqualTo: shopId)
        .where('sku', isEqualTo: sku)
        .get();
    return snap.docs.where((d) => d.id != excludeId).isEmpty;
  }

  @override
  Future<String> generateSku(String shopId, String? prefix) async {
    final snap = await _col.where('shop_id', isEqualTo: shopId).get();
    final next = snap.docs.length + 1;
    final base = (prefix == null || prefix.isEmpty) ? 'SKU' : prefix;
    var sku = '$base-${next.toString().padLeft(4, '0')}';
    // Guard against collisions from archived/gaps.
    var n = next;
    while (!await isSkuUnique(shopId, sku)) {
      n++;
      sku = '$base-${n.toString().padLeft(4, '0')}';
    }
    return sku;
  }
}
