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
