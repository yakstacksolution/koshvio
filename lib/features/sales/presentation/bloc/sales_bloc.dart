import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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

class VoidSaleRequested extends SalesEvent {
  const VoidSaleRequested(this.saleId);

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
  });

  final SalesStatus status;
  final List<SaleEntity> sales;
  final String? shopId;
  final String? errorMessage;

  SalesState copyWith({
    SalesStatus? status,
    List<SaleEntity>? sales,
    String? shopId,
    String? errorMessage,
    bool clearError = false,
  }) {
    return SalesState(
      status: status ?? this.status,
      sales: sales ?? this.sales,
      shopId: shopId ?? this.shopId,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [status, sales, shopId, errorMessage];
}

class SalesBloc extends Bloc<SalesEvent, SalesState> {
  SalesBloc({required this.repository}) : super(const SalesState()) {
    on<LoadSalesRequested>(_onLoad);
    on<VoidSaleRequested>(_onVoid);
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
      (sales) => emit(
        state.copyWith(
          status: SalesStatus.loaded,
          sales: sales,
          clearError: true,
        ),
      ),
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
        emit(state.copyWith(status: SalesStatus.success, clearError: true));
        final shopId = state.shopId;
        if (shopId != null) add(LoadSalesRequested(shopId));
      },
    );
  }
}
