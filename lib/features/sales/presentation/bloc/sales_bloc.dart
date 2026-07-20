import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/pagination/paginated.dart';
import '../../domain/entities/sale_entity.dart';
import '../../domain/repositories/sales_repository.dart';

sealed class SalesEvent extends Equatable {
  const SalesEvent();

  @override
  List<Object?> get props => [];
}

class LoadSalesRequested extends SalesEvent {
  const LoadSalesRequested(this.shopId);

  final String shopId;

  @override
  List<Object?> get props => [shopId];
}

class LoadMoreSalesRequested extends SalesEvent {
  const LoadMoreSalesRequested();
}

class VoidSaleRequested extends SalesEvent {
  const VoidSaleRequested(this.saleId);

  final String saleId;

  @override
  List<Object?> get props => [saleId];
}

class SaleCreatedApplied extends SalesEvent {
  const SaleCreatedApplied(this.sale);

  final SaleEntity sale;

  @override
  List<Object?> get props => [sale];
}

class SalePaymentApplied extends SalesEvent {
  const SalePaymentApplied(this.saleId, this.paidAmount, this.balanceDue);

  final String saleId;
  final double paidAmount;
  final double balanceDue;

  @override
  List<Object?> get props => [saleId, paidAmount, balanceDue];
}

class SaleVoidedApplied extends SalesEvent {
  const SaleVoidedApplied(this.saleId);

  final String saleId;

  @override
  List<Object?> get props => [saleId];
}

enum SalesStatus { initial, loading, loaded, saving, success, failure }

class SalesState extends Equatable {
  const SalesState({
    this.status = SalesStatus.initial,
    this.sales = const [],
    this.shopId,
    this.errorMessage,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
    this.cursor,
  });

  final SalesStatus status;
  final List<SaleEntity> sales;
  final String? shopId;
  final String? errorMessage;

  /// Pagination bookkeeping.
  final bool hasReachedMax;
  final bool isLoadingMore;
  final DocumentSnapshot? cursor;

  SalesState copyWith({
    SalesStatus? status,
    List<SaleEntity>? sales,
    String? shopId,
    String? errorMessage,
    bool clearError = false,
    bool? hasReachedMax,
    bool? isLoadingMore,
    DocumentSnapshot? cursor,
  }) {
    return SalesState(
      status: status ?? this.status,
      sales: sales ?? this.sales,
      shopId: shopId ?? this.shopId,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      hasReachedMax: hasReachedMax ?? this.hasReachedMax,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      cursor: cursor ?? this.cursor,
    );
  }

  @override
  List<Object?> get props => [
    status,
    sales,
    shopId,
    errorMessage,
    hasReachedMax,
    isLoadingMore,
  ];
}

class SalesBloc extends Bloc<SalesEvent, SalesState> {
  SalesBloc({required this.repository}) : super(const SalesState()) {
    on<LoadSalesRequested>(_onLoad);
    on<LoadMoreSalesRequested>(_onLoadMore);
    on<VoidSaleRequested>(_onVoid);
    on<SaleCreatedApplied>(_onSaleCreatedApplied);
    on<SalePaymentApplied>(_onSalePaymentApplied);
    on<SaleVoidedApplied>(_onSaleVoidedApplied);
  }

  final SalesRepository repository;

  Future<void> _onLoad(
    LoadSalesRequested event,
    Emitter<SalesState> emit,
  ) async {
    emit(
      state.copyWith(
        status: SalesStatus.loading,
        shopId: event.shopId,
        clearError: true,
      ),
    );
    final result = await repository.getSales(event.shopId);
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SalesStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (page) => emit(
        state.copyWith(
          status: SalesStatus.loaded,
          sales: page.items,
          cursor: page.cursor,
          hasReachedMax: !page.hasMore,
          isLoadingMore: false,
          clearError: true,
        ),
      ),
    );
  }

  Future<void> _onLoadMore(
    LoadMoreSalesRequested event,
    Emitter<SalesState> emit,
  ) async {
    final shopId = state.shopId;
    if (shopId == null ||
        state.hasReachedMax ||
        state.isLoadingMore ||
        state.status == SalesStatus.loading) {
      return;
    }

    emit(state.copyWith(isLoadingMore: true));
    final result = await repository.getSales(
      shopId,
      page: PageQuery(startAfter: state.cursor),
    );
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: SalesStatus.failure,
          errorMessage: failure.message,
          isLoadingMore: false,
        ),
      ),
      (page) {
        final merged = [
          ...state.sales,
          ...page.items.where(
            (s) => state.sales.every((existing) => existing.id != s.id),
          ),
        ];
        emit(
          state.copyWith(
            status: SalesStatus.loaded,
            sales: merged,
            cursor: page.cursor,
            hasReachedMax: !page.hasMore,
            isLoadingMore: false,
            clearError: true,
          ),
        );
      },
    );
  }

  Future<void> _onVoid(
    VoidSaleRequested event,
    Emitter<SalesState> emit,
  ) async {
    emit(state.copyWith(status: SalesStatus.saving, clearError: true));
    final result = await repository.voidSale(event.saleId);
    await result.fold(
      (failure) async => emit(
        state.copyWith(
          status: SalesStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (_) async {
        _applySaleVoided(event.saleId, emit);
      },
    );
  }

  void _onSaleCreatedApplied(
    SaleCreatedApplied event,
    Emitter<SalesState> emit,
  ) {
    final sales = [
      event.sale,
      ...state.sales.where((sale) => sale.id != event.sale.id),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    emit(
      state.copyWith(
        status: SalesStatus.success,
        sales: sales,
        shopId: event.sale.shopId,
        clearError: true,
      ),
    );
  }

  void _onSalePaymentApplied(
    SalePaymentApplied event,
    Emitter<SalesState> emit,
  ) {
    final sales = state.sales.map((sale) {
      if (sale.id != event.saleId) return sale;
      return sale.copyWith(
        paidAmount: event.paidAmount,
        balanceDue: event.balanceDue,
        paymentStatus: event.balanceDue <= 0 ? 'paid' : 'partial',
      );
    }).toList();
    emit(
      state.copyWith(
        status: SalesStatus.success,
        sales: sales,
        clearError: true,
      ),
    );
  }

  void _onSaleVoidedApplied(SaleVoidedApplied event, Emitter<SalesState> emit) {
    _applySaleVoided(event.saleId, emit);
  }

  void _applySaleVoided(String saleId, Emitter<SalesState> emit) {
    final sales = state.sales.map((sale) {
      if (sale.id != saleId) return sale;
      return sale.copyWith(status: 'voided', voidedAt: DateTime.now());
    }).toList();
    emit(
      state.copyWith(
        status: SalesStatus.success,
        sales: sales,
        clearError: true,
      ),
    );
  }
}
