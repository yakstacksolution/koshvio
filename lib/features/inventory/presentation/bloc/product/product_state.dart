import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../../../domain/entities/product_entity.dart';

enum ProductStatus { initial, loading, loaded, saving, saved, failure }

class ProductState extends Equatable {
  final ProductStatus status;
  final List<ProductEntity> products;
  final ProductFilter? filter;
  final String? errorMessage;

  /// Pagination bookkeeping.
  final bool hasReachedMax;
  final bool isLoadingMore;
  final DocumentSnapshot? cursor;

  const ProductState({
    this.status = ProductStatus.initial,
    this.products = const [],
    this.filter,
    this.errorMessage,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
    this.cursor,
  });

  int get lowStockCount =>
      products.where((p) => p.stockStatus == StockStatus.low).length;
  int get outOfStockCount =>
      products.where((p) => p.stockStatus == StockStatus.outOfStock).length;
  double get totalStockValue =>
      products.fold(0.0, (total, p) => total + p.stockValue);

  ProductState copyWith({
    ProductStatus? status,
    List<ProductEntity>? products,
    ProductFilter? filter,
    String? errorMessage,
    bool? hasReachedMax,
    bool? isLoadingMore,
    DocumentSnapshot? cursor,
  }) {
    return ProductState(
      status: status ?? this.status,
      products: products ?? this.products,
      filter: filter ?? this.filter,
      errorMessage: errorMessage,
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      cursor: cursor ?? this.cursor,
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
    hasReachedMax,
    isLoadingMore,
  ];
}
