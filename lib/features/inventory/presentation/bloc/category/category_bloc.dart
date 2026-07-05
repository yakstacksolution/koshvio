import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/repositories/category_repository.dart';
import 'category_event.dart';
import 'category_state.dart';

class CategoryBloc extends Bloc<CategoryEvent, CategoryState> {
  final CategoryRepository repository;
  String? _shopId;

  CategoryBloc({required this.repository}) : super(const CategoryState()) {
    on<LoadCategoriesRequested>(_onLoad);
    on<AddCategoryRequested>(_onAdd);
    on<UpdateCategoryRequested>(_onUpdate);
    on<ToggleCategoryActiveRequested>(_onToggle);
    on<DeleteCategoryRequested>(_onDelete);
  }

  Future<void> _onLoad(
    LoadCategoriesRequested e,
    Emitter<CategoryState> emit,
  ) async {
    _shopId = e.shopId;
    emit(state.copyWith(status: CategoryStatus.loading));
    final result = await repository.getCategories(e.shopId);
    result.fold(
      (f) => emit(
        state.copyWith(status: CategoryStatus.failure, errorMessage: f.message),
      ),
      (cats) =>
          emit(state.copyWith(status: CategoryStatus.loaded, categories: cats)),
    );
  }

  Future<void> _reload(Emitter<CategoryState> emit) async {
    if (_shopId == null) return;
    final result = await repository.getCategories(_shopId!);
    result.fold(
      (f) => emit(
        state.copyWith(status: CategoryStatus.failure, errorMessage: f.message),
      ),
      (cats) => emit(
        state.copyWith(status: CategoryStatus.success, categories: cats),
      ),
    );
  }

  Future<void> _onAdd(
    AddCategoryRequested e,
    Emitter<CategoryState> emit,
  ) async {
    emit(state.copyWith(status: CategoryStatus.saving));
    final result = await repository.addCategory(
      businessId: e.businessId,
      shopId: e.shopId,
      name: e.name,
    );
    await result.fold(
      (f) async => emit(
        state.copyWith(status: CategoryStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onUpdate(
    UpdateCategoryRequested e,
    Emitter<CategoryState> emit,
  ) async {
    emit(state.copyWith(status: CategoryStatus.saving));
    final result = await repository.updateCategory(e.categoryId, {
      'name': e.name,
    });
    await result.fold(
      (f) async => emit(
        state.copyWith(status: CategoryStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onToggle(
    ToggleCategoryActiveRequested e,
    Emitter<CategoryState> emit,
  ) async {
    final result = await repository.updateCategory(e.categoryId, {
      'active': e.active,
    });
    await result.fold(
      (f) async => emit(
        state.copyWith(status: CategoryStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onDelete(
    DeleteCategoryRequested e,
    Emitter<CategoryState> emit,
  ) async {
    final result = await repository.deleteCategory(e.categoryId);
    await result.fold(
      (f) async => emit(
        state.copyWith(status: CategoryStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }
}
