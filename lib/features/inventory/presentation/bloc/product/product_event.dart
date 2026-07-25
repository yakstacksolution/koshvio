import 'dart:io';

import 'package:equatable/equatable.dart';

import '../../../domain/entities/product_entity.dart';

abstract class ProductEvent extends Equatable {
  const ProductEvent();

  @override
  List<Object?> get props => [];
}

class LoadProductsRequested extends ProductEvent {
  final ProductFilter filter;
  const LoadProductsRequested(this.filter);

  @override
  List<Object?> get props => [filter.shopId];
}

class LoadMoreProductsRequested extends ProductEvent {
  const LoadMoreProductsRequested();
}

class SearchProductsChanged extends ProductEvent {
  final String text;
  const SearchProductsChanged(this.text);

  @override
  List<Object?> get props => [text];
}

class ProductCategoryFilterChanged extends ProductEvent {
  final String? categoryId;
  const ProductCategoryFilterChanged(this.categoryId);

  @override
  List<Object?> get props => [categoryId];
}

class ProductStockFilterChanged extends ProductEvent {
  final ProductStockFilter stockFilter;
  const ProductStockFilterChanged(this.stockFilter);

  @override
  List<Object?> get props => [stockFilter];
}

class ProductArchivedFilterChanged extends ProductEvent {
  const ProductArchivedFilterChanged(this.archivedOnly);

  /// When true, show only archived products.
  final bool archivedOnly;

  @override
  List<Object?> get props => [archivedOnly];
}

class AddProductRequested extends ProductEvent {
  final ProductEntity product;
  final File? image;
  const AddProductRequested(this.product, {this.image});

  @override
  List<Object?> get props => [product];
}

class EditProductRequested extends ProductEvent {
  final String productId;
  final Map<String, dynamic> data;
  final File? image;
  const EditProductRequested(this.productId, this.data, {this.image});

  @override
  List<Object?> get props => [productId, data];
}

class ArchiveProductRequested extends ProductEvent {
  final String productId;
  const ArchiveProductRequested(this.productId);

  @override
  List<Object?> get props => [productId];
}

class RestoreProductRequested extends ProductEvent {
  const RestoreProductRequested(this.productId);

  final String productId;

  @override
  List<Object?> get props => [productId];
}
