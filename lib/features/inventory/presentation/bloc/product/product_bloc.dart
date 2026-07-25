import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../../core/pagination/paginated.dart';
import '../../../domain/entities/product_entity.dart';
import '../../../domain/repositories/product_repository.dart';
import 'product_event.dart';
import 'product_state.dart';

class ProductBloc extends Bloc<ProductEvent, ProductState> {
  final ProductRepository repository;

  ProductBloc({required this.repository}) : super(const ProductState()) {
    on<LoadProductsRequested>(_onLoad);
    on<LoadMoreProductsRequested>(_onLoadMore);
    on<SearchProductsChanged>(_onSearch);
    on<ProductCategoryFilterChanged>(_onCategoryFilter);
    on<ProductStockFilterChanged>(_onStockFilter);
    on<ProductArchivedFilterChanged>(_onArchivedFilter);
    on<AddProductRequested>(_onAdd);
    on<EditProductRequested>(_onEdit);
    on<ArchiveProductRequested>(_onArchive);
    on<RestoreProductRequested>(_onRestore);
  }

  bool _isSearching(ProductFilter filter) =>
      (filter.searchText?.trim().isNotEmpty ?? false);

  /// Loads the first page for [filter], replacing the current list.
  Future<void> _fetch(ProductFilter filter, Emitter<ProductState> emit) async {
    emit(
      state.copyWith(
        status: ProductStatus.loading,
        filter: filter,
        isLoadingMore: false,
      ),
    );
    final result = await repository.getProducts(filter);
    result.fold(
      (f) => emit(
        state.copyWith(status: ProductStatus.failure, errorMessage: f.message),
      ),
      (page) => emit(
        state.copyWith(
          status: ProductStatus.loaded,
          products: page.items,
          cursor: page.cursor,
          hasReachedMax: !page.hasMore,
        ),
      ),
    );
  }

  Future<void> _onLoadMore(
    LoadMoreProductsRequested e,
    Emitter<ProductState> emit,
  ) async {
    final filter = state.filter;
    if (filter == null ||
        state.hasReachedMax ||
        state.isLoadingMore ||
        state.status == ProductStatus.loading ||
        _isSearching(filter)) {
      return;
    }

    emit(state.copyWith(isLoadingMore: true));
    final result = await repository.getProducts(
      filter,
      page: PageQuery(startAfter: state.cursor),
    );
    result.fold(
      (f) => emit(
        state.copyWith(
          status: ProductStatus.failure,
          errorMessage: f.message,
          isLoadingMore: false,
        ),
      ),
      (page) => emit(
        state.copyWith(
          status: ProductStatus.loaded,
          products: [...state.products, ...page.items],
          cursor: page.cursor,
          hasReachedMax: !page.hasMore,
          isLoadingMore: false,
        ),
      ),
    );
  }

  Future<void> _onLoad(
    LoadProductsRequested e,
    Emitter<ProductState> emit,
  ) async {
    await _fetch(e.filter, emit);
  }

  Future<void> _onSearch(
    SearchProductsChanged e,
    Emitter<ProductState> emit,
  ) async {
    final filter = state.filter;
    if (filter == null) return;
    await _fetch(filter.copyWith(searchText: e.text), emit);
  }

  Future<void> _onCategoryFilter(
    ProductCategoryFilterChanged e,
    Emitter<ProductState> emit,
  ) async {
    final filter = state.filter;
    if (filter == null) return;
    await _fetch(
      e.categoryId == null
          ? filter.copyWith(clearCategory: true)
          : filter.copyWith(categoryId: e.categoryId),
      emit,
    );
  }

  Future<void> _onStockFilter(
    ProductStockFilterChanged e,
    Emitter<ProductState> emit,
  ) async {
    final filter = state.filter;
    if (filter == null) return;
    await _fetch(filter.copyWith(stockFilter: e.stockFilter), emit);
  }

  Future<void> _onArchivedFilter(
    ProductArchivedFilterChanged e,
    Emitter<ProductState> emit,
  ) async {
    final filter = state.filter;
    if (filter == null) return;
    await _fetch(filter.copyWith(archivedOnly: e.archivedOnly), emit);
  }

  Future<void> _onAdd(AddProductRequested e, Emitter<ProductState> emit) async {
    emit(state.copyWith(status: ProductStatus.saving));
    final result = await repository.addProduct(e.product, image: e.image);
    await result.fold(
      (f) async => emit(
        state.copyWith(status: ProductStatus.failure, errorMessage: f.message),
      ),
      (_) async {
        emit(state.copyWith(status: ProductStatus.saved));
        if (state.filter != null) await _fetch(state.filter!, emit);
      },
    );
  }

  Future<void> _onEdit(
    EditProductRequested e,
    Emitter<ProductState> emit,
  ) async {
    emit(state.copyWith(status: ProductStatus.saving));
    final result = await repository.editProduct(
      e.productId,
      e.data,
      image: e.image,
    );
    await result.fold(
      (f) async => emit(
        state.copyWith(status: ProductStatus.failure, errorMessage: f.message),
      ),
      (_) async {
        emit(state.copyWith(status: ProductStatus.saved));
        if (state.filter != null) await _fetch(state.filter!, emit);
      },
    );
  }

  Future<void> _onArchive(
    ArchiveProductRequested e,
    Emitter<ProductState> emit,
  ) async {
    emit(state.copyWith(status: ProductStatus.saving));
    final result = await repository.archiveProduct(e.productId);
    await result.fold(
      (f) async => emit(
        state.copyWith(status: ProductStatus.failure, errorMessage: f.message),
      ),
      (_) async {
        if (state.filter != null) {
          await _fetch(state.filter!, emit);
        } else {
          emit(state.copyWith(status: ProductStatus.saved));
        }
      },
    );
  }

  Future<void> _onRestore(
    RestoreProductRequested e,
    Emitter<ProductState> emit,
  ) async {
    emit(state.copyWith(status: ProductStatus.saving));
    final result = await repository.restoreProduct(e.productId);
    await result.fold(
      (failure) async => emit(
        state.copyWith(
          status: ProductStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (_) async {
        if (state.filter != null) {
          await _fetch(state.filter!, emit);
        } else {
          emit(state.copyWith(status: ProductStatus.saved));
        }
      },
    );
  }
}
