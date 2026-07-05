import 'package:equatable/equatable.dart';

abstract class CategoryEvent extends Equatable {
  const CategoryEvent();

  @override
  List<Object?> get props => [];
}

class LoadCategoriesRequested extends CategoryEvent {
  final String shopId;
  const LoadCategoriesRequested(this.shopId);

  @override
  List<Object?> get props => [shopId];
}

class AddCategoryRequested extends CategoryEvent {
  final String businessId;
  final String shopId;
  final String name;

  const AddCategoryRequested({
    required this.businessId,
    required this.shopId,
    required this.name,
  });

  @override
  List<Object?> get props => [businessId, shopId, name];
}

class UpdateCategoryRequested extends CategoryEvent {
  final String categoryId;
  final String name;

  const UpdateCategoryRequested({required this.categoryId, required this.name});

  @override
  List<Object?> get props => [categoryId, name];
}

class ToggleCategoryActiveRequested extends CategoryEvent {
  final String categoryId;
  final bool active;
  const ToggleCategoryActiveRequested(this.categoryId, this.active);

  @override
  List<Object?> get props => [categoryId, active];
}

class DeleteCategoryRequested extends CategoryEvent {
  final String categoryId;
  const DeleteCategoryRequested(this.categoryId);

  @override
  List<Object?> get props => [categoryId];
}
