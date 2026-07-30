import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../../core/pagination/paginated.dart';
import '../../../../core/services/cloudinary_service.dart';
import '../../../../core/utils/clock.dart';
import '../../domain/entities/product_entity.dart';
import '../models/product_model.dart';

abstract class ProductRemoteDataSource {
  Future<PageResult<ProductModel>> getProducts(
    ProductFilter filter, {
    PageQuery page,
  });
  Future<ProductModel> getProduct(String productId);
  Future<ProductModel> addProduct(ProductEntity product, {File? image});
  Future<void> editProduct(
    String productId,
    Map<String, dynamic> data, {
    File? image,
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
  Future<PageResult<ProductModel>> getProducts(
    ProductFilter filter, {
    PageQuery page = const PageQuery(),
  }) async {
    final text = filter.searchText?.trim().toLowerCase();
    final searching = text != null && text.isNotEmpty;

    Query<Map<String, dynamic>> query = _col.where(
      'shop_id',
      isEqualTo: filter.shopId,
    );

    if (filter.archivedOnly) {
      query = query.where('archived', isEqualTo: true);
    } else if (!filter.includeArchived) {
      query = query.where('archived', isEqualTo: false);
    }
    if (filter.categoryId != null) {
      query = query.where('category_id', isEqualTo: filter.categoryId);
    }

    // Push the stock filter to Firestore using the flags the write paths keep
    // up to date (is_low_stock / is_out_of_stock).
    switch (filter.stockFilter) {
      case ProductStockFilter.low:
        query = query.where('is_low_stock', isEqualTo: true);
        break;
      case ProductStockFilter.outOfStock:
        query = query.where('is_out_of_stock', isEqualTo: true);
        break;
      case ProductStockFilter.inStock:
        query = query
            .where('is_out_of_stock', isEqualTo: false)
            .where('is_low_stock', isEqualTo: false);
        break;
      case ProductStockFilter.all:
        break;
    }

    // Free-text search returns few rows and can't be expressed as a Firestore
    // query, so it bypasses pagination and filters the full matching set.
    if (searching) {
      final snap = await query.get();
      var products = snap.docs
          .map((d) => ProductModel.fromFirestore(d.data(), d.id))
          .where((p) {
            return p.name.toLowerCase().contains(text) ||
                p.sku.toLowerCase().contains(text) ||
                (p.barcode?.toLowerCase().contains(text) ?? false) ||
                (p.supplierName?.toLowerCase().contains(text) ?? false) ||
                (p.supplierPhone?.toLowerCase().contains(text) ?? false);
          })
          .toList();
      products.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
      return PageResult(items: products, hasMore: false);
    }

    query = query
        .orderBy('created_at', descending: true)
        .orderBy(FieldPath.documentId, descending: true)
        .limit(page.limit);
    if (page.startAfter != null) {
      query = query.startAfterDocument(page.startAfter!);
    }

    QuerySnapshot<Map<String, dynamic>> snap;
    try {
      snap = await query.get();
    } on FirebaseException catch (error) {
      if (!{'failed-precondition', 'invalid-argument'}.contains(error.code)) {
        rethrow;
      }
      final fallback = await _col
          .where('shop_id', isEqualTo: filter.shopId)
          .get();
      final products =
          fallback.docs
              .map((d) => ProductModel.fromFirestore(d.data(), d.id))
              .where((product) {
                if (!filter.includeArchived &&
                    product.archived != filter.archivedOnly) {
                  return false;
                }
                if (filter.categoryId != null &&
                    product.categoryId != filter.categoryId) {
                  return false;
                }
                return switch (filter.stockFilter) {
                  ProductStockFilter.low =>
                    product.stockStatus == StockStatus.low,
                  ProductStockFilter.outOfStock =>
                    product.stockStatus == StockStatus.outOfStock,
                  ProductStockFilter.inStock =>
                    product.stockStatus == StockStatus.inStock,
                  ProductStockFilter.all => true,
                };
              })
              .toList()
            ..sort((a, b) {
              final date = b.createdAt.compareTo(a.createdAt);
              return date != 0 ? date : b.id.compareTo(a.id);
            });
      return PageResult(items: products, hasMore: false);
    }

    final products = snap.docs
        .map((d) => ProductModel.fromFirestore(d.data(), d.id))
        .toList();

    return PageResult(
      items: products,
      cursor: snap.docs.isNotEmpty ? snap.docs.last : page.startAfter,
      hasMore: snap.docs.length == page.limit,
    );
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
      supplierName: product.supplierName,
      supplierPhone: product.supplierPhone,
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

    final createdTs = nowTs();
    final batch = firestore.batch();
    batch.set(ref, {
      ...model.toFirestore(),
      'created_at': createdTs,
      'updated_at': createdTs,
      'synced_at': FieldValue.serverTimestamp(),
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
        'created_at': createdTs,
      });
    }
    // Not awaited: offline the commit Future stays pending until reconnect,
    // while the local cache is updated synchronously.
    unawaited(batch.commit());

    return model;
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
    batch.update(_col.doc(productId), {...data, 'updated_at': nowTs()});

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
    unawaited(batch.commit());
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
      'updated_at': nowTs(),
    });
    if (catId != null) {
      batch.update(firestore.collection('categories').doc(catId), {
        'product_count': FieldValue.increment(-1),
      });
    }
    unawaited(batch.commit());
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
      'updated_at': nowTs(),
    });
    if (catId != null) {
      batch.update(firestore.collection('categories').doc(catId), {
        'product_count': FieldValue.increment(1),
      });
    }
    unawaited(batch.commit());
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
