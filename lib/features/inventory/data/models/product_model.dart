import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/entities/product_entity.dart';

class ProductModel extends ProductEntity {
  const ProductModel({
    required super.id,
    required super.businessId,
    required super.shopId,
    required super.name,
    required super.sku,
    super.barcode,
    super.categoryId,
    super.brand,
    super.supplierName,
    super.supplierPhone,
    required super.unitId,
    super.imageUrl,
    super.purchasePrice,
    super.sellingPrice,
    super.openingStock,
    super.currentStock,
    super.inventoryValue,
    super.minStockLevel,
    super.taxable,
    super.tracksBatches,
    super.status,
    super.archived,
    required super.createdBy,
    required super.createdAt,
    super.updatedAt,
  });

  factory ProductModel.fromFirestore(Map<String, dynamic> j, String id) {
    final purchasePrice = (j['purchase_price'] as num?)?.toDouble() ?? 0;
    final currentStock = (j['current_stock'] as num?)?.toDouble() ?? 0;
    return ProductModel(
      id: id,
      businessId: j['business_id'] as String? ?? '',
      shopId: j['shop_id'] as String? ?? '',
      name: j['name'] as String? ?? '',
      sku: j['sku'] as String? ?? '',
      barcode: j['barcode'] as String?,
      categoryId: j['category_id'] as String?,
      brand: j['brand'] as String?,
      supplierName: j['supplier_name'] as String?,
      supplierPhone: j['supplier_phone'] as String?,
      unitId: j['unit_id'] as String? ?? '',
      imageUrl: j['image_url'] as String?,
      purchasePrice: purchasePrice,
      sellingPrice: (j['selling_price'] as num?)?.toDouble() ?? 0,
      openingStock: (j['opening_stock'] as num?)?.toDouble() ?? 0,
      currentStock: currentStock,
      inventoryValue:
          (j['inventory_value'] as num?)?.toDouble() ??
          (currentStock * purchasePrice),
      minStockLevel: (j['min_stock_level'] as num?)?.toDouble() ?? 0,
      taxable: j['taxable'] as bool? ?? false,
      tracksBatches: j['tracks_batches'] as bool? ?? false,
      status: j['status'] as String? ?? 'active',
      archived: j['archived'] as bool? ?? false,
      createdBy: j['created_by'] as String? ?? '',
      createdAt: (j['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (j['updated_at'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'business_id': businessId,
      'shop_id': shopId,
      'name': name,
      'name_lower': name.toLowerCase(),
      'sku': sku,
      'barcode': barcode,
      'category_id': categoryId,
      'brand': brand,
      'supplier_name': supplierName,
      'supplier_phone': supplierPhone,
      'unit_id': unitId,
      'image_url': imageUrl,
      'purchase_price': purchasePrice,
      'selling_price': sellingPrice,
      'opening_stock': openingStock,
      'current_stock': currentStock,
      'inventory_value': inventoryValue,
      'min_stock_level': minStockLevel,
      'is_low_stock': currentStock > 0 && currentStock <= minStockLevel,
      'is_out_of_stock': currentStock <= 0,
      'taxable': taxable,
      'tracks_batches': tracksBatches,
      'status': status,
      'archived': archived,
      'created_by': createdBy,
    };
  }
}
