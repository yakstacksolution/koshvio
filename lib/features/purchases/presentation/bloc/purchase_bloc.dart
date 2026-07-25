import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/pagination/paginated.dart';
import '../../domain/entities/purchase_entity.dart';
import '../../domain/repositories/purchase_repository.dart';

sealed class PurchaseEvent extends Equatable {
  const PurchaseEvent();

  @override
  List<Object?> get props => [];
}

class LoadPurchasesRequested extends PurchaseEvent {
  const LoadPurchasesRequested(this.shopId);

  final String shopId;

  @override
  List<Object?> get props => [shopId];
}

class LoadMorePurchasesRequested extends PurchaseEvent {
  const LoadMorePurchasesRequested();
}

class PurchaseCreatedApplied extends PurchaseEvent {
  const PurchaseCreatedApplied(this.purchase);

  final PurchaseEntity purchase;

  @override
  List<Object?> get props => [purchase];
}

class PurchasePaymentApplied extends PurchaseEvent {
  const PurchasePaymentApplied(this.purchase);

  final PurchaseEntity purchase;

  @override
  List<Object?> get props => [purchase];
}

enum PurchaseStatus { initial, loading, loaded, success, failure }

class PurchaseState extends Equatable {
  const PurchaseState({
    this.status = PurchaseStatus.initial,
    this.purchases = const [],
    this.shopId,
    this.errorMessage,
    this.hasReachedMax = false,
    this.isLoadingMore = false,
    this.cursor,
  });

  final PurchaseStatus status;
  final List<PurchaseEntity> purchases;
  final String? shopId;
  final String? errorMessage;
  final bool hasReachedMax;
  final bool isLoadingMore;
  final DocumentSnapshot? cursor;

  PurchaseState copyWith({
    PurchaseStatus? status,
    List<PurchaseEntity>? purchases,
    String? shopId,
    String? errorMessage,
    bool clearError = false,
    bool? hasReachedMax,
    bool? isLoadingMore,
    DocumentSnapshot? cursor,
  }) {
    return PurchaseState(
      status: status ?? this.status,
      purchases: purchases ?? this.purchases,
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
    purchases,
    shopId,
    errorMessage,
    hasReachedMax,
    isLoadingMore,
  ];
}

class PurchaseBloc extends Bloc<PurchaseEvent, PurchaseState> {
  PurchaseBloc({required this.repository}) : super(const PurchaseState()) {
    on<LoadPurchasesRequested>(_onLoad);
    on<LoadMorePurchasesRequested>(_onLoadMore);
    on<PurchaseCreatedApplied>(_onCreatedApplied);
    on<PurchasePaymentApplied>(_onPaymentApplied);
  }

  final PurchaseRepository repository;

  Future<void> _onLoad(
    LoadPurchasesRequested event,
    Emitter<PurchaseState> emit,
  ) async {
    emit(
      state.copyWith(
        status: PurchaseStatus.loading,
        shopId: event.shopId,
        clearError: true,
      ),
    );
    final result = await repository.getPurchases(event.shopId);
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: PurchaseStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (page) => emit(
        state.copyWith(
          status: PurchaseStatus.loaded,
          purchases: page.items,
          cursor: page.cursor,
          hasReachedMax: !page.hasMore,
          isLoadingMore: false,
          clearError: true,
        ),
      ),
    );
  }

  Future<void> _onLoadMore(
    LoadMorePurchasesRequested event,
    Emitter<PurchaseState> emit,
  ) async {
    final shopId = state.shopId;
    if (shopId == null ||
        state.hasReachedMax ||
        state.isLoadingMore ||
        state.status == PurchaseStatus.loading) {
      return;
    }

    emit(state.copyWith(isLoadingMore: true));
    final result = await repository.getPurchases(
      shopId,
      page: PageQuery(startAfter: state.cursor),
    );
    result.fold(
      (failure) => emit(
        state.copyWith(
          status: PurchaseStatus.failure,
          errorMessage: failure.message,
          isLoadingMore: false,
        ),
      ),
      (page) {
        final merged = [
          ...state.purchases,
          ...page.items.where(
            (p) => state.purchases.every((existing) => existing.id != p.id),
          ),
        ];
        emit(
          state.copyWith(
            status: PurchaseStatus.loaded,
            purchases: merged,
            cursor: page.cursor,
            hasReachedMax: !page.hasMore,
            isLoadingMore: false,
            clearError: true,
          ),
        );
      },
    );
  }

  void _onCreatedApplied(
    PurchaseCreatedApplied event,
    Emitter<PurchaseState> emit,
  ) {
    final purchases = [
      event.purchase,
      ...state.purchases.where((p) => p.id != event.purchase.id),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    emit(
      state.copyWith(
        status: PurchaseStatus.success,
        purchases: purchases,
        shopId: event.purchase.shopId,
        clearError: true,
      ),
    );
  }

  void _onPaymentApplied(
    PurchasePaymentApplied event,
    Emitter<PurchaseState> emit,
  ) {
    emit(
      state.copyWith(
        status: PurchaseStatus.success,
        purchases: state.purchases
            .map(
              (purchase) =>
                  purchase.id == event.purchase.id ? event.purchase : purchase,
            )
            .toList(),
        clearError: true,
      ),
    );
  }
}
