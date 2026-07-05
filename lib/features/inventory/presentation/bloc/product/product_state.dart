import 'package:equatable/equatable.dart';

import '../../../domain/entities/product_entity.dart';

enum ProductStatus { initial, loading, loaded, saving, saved, failure }

class ProductState extends Equatable {
  final ProductStatus status;
  final List<ProductEntity> products;
  final ProductFilter? filter;
  final String? errorMessage;

  const ProductState({
    this.status = ProductStatus.initial,
    this.products = const [],
    this.filter,
    this.errorMessage,
  });

  int get lowStockCount =>
      products.where((p) => p.stockStatus == StockStatus.low).length;
  int get outOfStockCount =>
      products.where((p) => p.stockStatus == StockStatus.outOfStock).length;
  double get totalStockValue =>
      products.fold(0.0, (sum, p) => sum + p.stockValue);

  ProductState copyWith({
    ProductStatus? status,
    List<ProductEntity>? products,
    ProductFilter? filter,
    String? errorMessage,
  }) {
    return ProductState(
      status: status ?? this.status,
      products: products ?? this.products,
      filter: filter ?? this.filter,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [
    status,
    products,
    filter?.searchText,
    filter?.categoryId,
    filter?.stockFilter,
    errorMessage,
  ];
}
