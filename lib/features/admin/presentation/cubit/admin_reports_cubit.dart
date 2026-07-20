import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/admin_shop.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/services/admin_analytics.dart';

class AdminReportsState extends Equatable {
  const AdminReportsState({
    this.preset = AdminRangePreset.month,
    this.shopsLoading = true,
    this.usersLoading = true,
    this.salesLoading = true,
    this.purchasesLoading = true,
    this.shops = const [],
    this.userCount = 0,
    this.sales = const [],
    this.purchases = const [],
    this.error,
  });

  final AdminRangePreset preset;
  final bool shopsLoading;
  final bool usersLoading;
  final bool salesLoading;
  final bool purchasesLoading;
  final List<AdminShop> shops;
  final int userCount;
  final List<SaleSummary> sales;
  final List<PurchaseSummary> purchases;
  final String? error;

  bool get hasBaseData => !shopsLoading && !usersLoading;
  bool get anyLoading =>
      shopsLoading || usersLoading || salesLoading || purchasesLoading;

  AdminStats get stats {
    final now = DateTime.now();
    return AdminStats.build(
      shops: shops,
      totalUsers: userCount,
      sales: sales,
      purchases: purchases,
      range: AdminDateRange.forPreset(preset, now),
      now: now,
    );
  }

  AdminReportsState copyWith({
    AdminRangePreset? preset,
    bool? shopsLoading,
    bool? usersLoading,
    bool? salesLoading,
    bool? purchasesLoading,
    List<AdminShop>? shops,
    int? userCount,
    List<SaleSummary>? sales,
    List<PurchaseSummary>? purchases,
    String? error,
  }) {
    return AdminReportsState(
      preset: preset ?? this.preset,
      shopsLoading: shopsLoading ?? this.shopsLoading,
      usersLoading: usersLoading ?? this.usersLoading,
      salesLoading: salesLoading ?? this.salesLoading,
      purchasesLoading: purchasesLoading ?? this.purchasesLoading,
      shops: shops ?? this.shops,
      userCount: userCount ?? this.userCount,
      sales: sales ?? this.sales,
      purchases: purchases ?? this.purchases,
      error: error,
    );
  }

  @override
  List<Object?> get props => [
    preset,
    shopsLoading,
    usersLoading,
    salesLoading,
    purchasesLoading,
    shops,
    userCount,
    sales,
    purchases,
    error,
  ];
}

class AdminReportsCubit extends Cubit<AdminReportsState> {
  AdminReportsCubit(this.repository) : super(const AdminReportsState());

  final AdminRepository repository;

  Future<void> load({AdminRangePreset? preset}) async {
    final activePreset = preset ?? state.preset;
    emit(
      state.copyWith(
        preset: activePreset,
        shopsLoading: true,
        usersLoading: true,
        salesLoading: true,
        purchasesLoading: true,
        error: null,
      ),
    );

    await Future.wait([
      _loadShops(),
      _loadUserCount(),
      _loadSales(),
      _loadPurchases(),
    ]);
  }

  void changeRange(AdminRangePreset preset) {
    emit(state.copyWith(preset: preset, error: null));
  }

  Future<void> _loadShops() async {
    final result = await repository.getSubscriptionShops();
    _emitResult<List<AdminShop>>(
      result,
      onSuccess: (shops) =>
          state.copyWith(shopsLoading: false, shops: shops, error: null),
      onFailure: (message) =>
          state.copyWith(shopsLoading: false, error: message),
    );
  }

  Future<void> _loadUserCount() async {
    final result = await repository.getUserCount();
    _emitResult<int>(
      result,
      onSuccess: (count) =>
          state.copyWith(usersLoading: false, userCount: count, error: null),
      onFailure: (message) =>
          state.copyWith(usersLoading: false, error: message),
    );
  }

  Future<void> _loadSales() async {
    final result = await repository.getSales();
    _emitResult<List<SaleSummary>>(
      result,
      onSuccess: (sales) =>
          state.copyWith(salesLoading: false, sales: sales, error: null),
      onFailure: (message) =>
          state.copyWith(salesLoading: false, error: message),
    );
  }

  Future<void> _loadPurchases() async {
    final result = await repository.getPurchases();
    _emitResult<List<PurchaseSummary>>(
      result,
      onSuccess: (purchases) => state.copyWith(
        purchasesLoading: false,
        purchases: purchases,
        error: null,
      ),
      onFailure: (message) =>
          state.copyWith(purchasesLoading: false, error: message),
    );
  }

  void _emitResult<T>(
    Either<Failure, T> result, {
    required AdminReportsState Function(T value) onSuccess,
    required AdminReportsState Function(String message) onFailure,
  }) {
    if (isClosed) return;
    result.fold(
      (failure) => emit(onFailure(failure.message)),
      (value) => emit(onSuccess(value)),
    );
  }
}
