import 'package:equatable/equatable.dart';

enum StockStatus { inStock, low, outOfStock }

class ProductEntity extends Equatable {
  final String id;
  final String businessId;
  final String shopId;
  final String name;
  final String sku;
  final String? barcode;
  final String? categoryId;
  final String? brand;
  final String? supplierName;
  final String? supplierPhone;
  final String unitId;
  final String? imageUrl;
  final double purchasePrice;
  final double sellingPrice;
  final double openingStock;
  final double currentStock;
  final double inventoryValue;
  final double minStockLevel;
  final bool taxable;
  final bool tracksBatches;
  final String status; // active | inactive
  final bool archived;
  final String createdBy;
  final DateTime createdAt;
  final DateTime? updatedAt;

  const ProductEntity({
    required this.id,
    required this.businessId,
    required this.shopId,
    required this.name,
    required this.sku,
    this.barcode,
    this.categoryId,
    this.brand,
    this.supplierName,
    this.supplierPhone,
    required this.unitId,
    this.imageUrl,
    this.purchasePrice = 0,
    this.sellingPrice = 0,
    this.openingStock = 0,
    this.currentStock = 0,
    this.inventoryValue = 0,
    this.minStockLevel = 0,
    this.taxable = false,
    this.tracksBatches = false,
    this.status = 'active',
    this.archived = false,
    required this.createdBy,
    required this.createdAt,
    this.updatedAt,
  });

  bool get isActive => status == 'active' && !archived;

  StockStatus get stockStatus {
    if (currentStock <= 0) return StockStatus.outOfStock;
    if (currentStock <= minStockLevel) return StockStatus.low;
    return StockStatus.inStock;
  }

  double get stockValue => inventoryValue;

  @override
  List<Object?> get props => [
    id,
    name,
    sku,
    barcode,
    categoryId,
    brand,
    supplierName,
    supplierPhone,
    unitId,
    imageUrl,
    purchasePrice,
    sellingPrice,
    currentStock,
    inventoryValue,
    minStockLevel,
    taxable,
    tracksBatches,
    status,
    archived,
    updatedAt,
  ];
}

/// Filters for querying the product list.
class ProductFilter {
  final String shopId;
  final String? searchText; // matches name / sku / barcode
  final String? categoryId;
  final bool includeArchived;

  /// When true, shows ONLY archived products (takes precedence over
  /// [includeArchived]).
  final bool archivedOnly;
  final ProductStockFilter stockFilter;

  const ProductFilter({
    required this.shopId,
    this.searchText,
    this.categoryId,
    this.includeArchived = false,
    this.archivedOnly = false,
    this.stockFilter = ProductStockFilter.all,
  });

  ProductFilter copyWith({
    String? searchText,
    String? categoryId,
    bool clearCategory = false,
    bool? includeArchived,
    bool? archivedOnly,
    ProductStockFilter? stockFilter,
  }) {
    return ProductFilter(
      shopId: shopId,
      searchText: searchText ?? this.searchText,
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      includeArchived: includeArchived ?? this.includeArchived,
      archivedOnly: archivedOnly ?? this.archivedOnly,
      stockFilter: stockFilter ?? this.stockFilter,
    );
  }
}

enum ProductStockFilter { all, low, outOfStock, inStock }
