import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../domain/entities/admin_shop.dart';
import '../../domain/entities/subscription.dart';
import '../../domain/repositories/admin_repository.dart';

class ShopFilter extends Equatable {
  const ShopFilter({this.query = '', this.status, this.subscription});

  final String query;
  final ShopAccessStatus? status;
  final SubscriptionStatus? subscription;

  ShopFilter copyWith({
    String? query,
    ShopAccessStatus? status,
    SubscriptionStatus? subscription,
    bool clearStatus = false,
    bool clearSubscription = false,
  }) {
    return ShopFilter(
      query: query ?? this.query,
      status: clearStatus ? null : (status ?? this.status),
      subscription: clearSubscription
          ? null
          : (subscription ?? this.subscription),
    );
  }

  @override
  List<Object?> get props => [query, status, subscription];
}

class ShopMgmtState extends Equatable {
  const ShopMgmtState({
    this.loading = true,
    this.shops = const [],
    this.error,
    this.filter = const ShopFilter(),
  });

  final bool loading;
  final List<AdminShop> shops;
  final String? error;
  final ShopFilter filter;

  List<AdminShop> get visibleShops {
    final now = DateTime.now();
    final q = filter.query.trim().toLowerCase();
    return shops.where((shop) {
      if (q.isNotEmpty) {
        final haystack =
            '${shop.name} ${shop.ownerName ?? ''} ${shop.ownerEmail ?? ''} '
                    '${shop.ownerPhone ?? ''}'
                .toLowerCase();
        if (!haystack.contains(q)) return false;
      }
      if (filter.status != null && shop.status != filter.status) return false;
      if (filter.subscription != null &&
          shop.subscription.effectiveStatus(now) != filter.subscription) {
        return false;
      }
      return true;
    }).toList();
  }

  ShopMgmtState copyWith({
    bool? loading,
    List<AdminShop>? shops,
    String? error,
    ShopFilter? filter,
  }) {
    return ShopMgmtState(
      loading: loading ?? this.loading,
      shops: shops ?? this.shops,
      error: error,
      filter: filter ?? this.filter,
    );
  }

  @override
  List<Object?> get props => [loading, shops, error, filter];
}

class ShopMgmtCubit extends Cubit<ShopMgmtState> {
  ShopMgmtCubit(this.repository) : super(const ShopMgmtState());

  final AdminRepository repository;

  Future<void> load() async {
    emit(state.copyWith(loading: true, error: null));
    final result = await repository.getShops();
    result.fold(
      (failure) => emit(state.copyWith(loading: false, error: failure.message)),
      (shops) => emit(state.copyWith(loading: false, shops: shops)),
    );
  }

  void setQuery(String query) =>
      emit(state.copyWith(filter: state.filter.copyWith(query: query)));

  void setStatusFilter(ShopAccessStatus? status) => emit(
    state.copyWith(
      filter: state.filter.copyWith(
        status: status,
        clearStatus: status == null,
      ),
    ),
  );

  void setSubscriptionFilter(SubscriptionStatus? status) => emit(
    state.copyWith(
      filter: state.filter.copyWith(
        subscription: status,
        clearSubscription: status == null,
      ),
    ),
  );

  /// Updates a shop's access status. Throws on failure so the calling
  /// confirmation dialog can surface the error inline.
  Future<void> updateStatus({
    required String shopId,
    required ShopAccessStatus status,
    String? reason,
  }) async {
    final result = await repository.updateShopStatus(
      shopId: shopId,
      status: status,
      reason: reason,
    );
    result.fold((failure) => throw Exception(failure.message), (_) {
      final updated = state.shops.map((shop) {
        if (shop.id != shopId) return shop;
        return AdminShop(
          id: shop.id,
          businessId: shop.businessId,
          name: shop.name,
          category: shop.category,
          shopType: shop.shopType,
          address: shop.address,
          ownerId: shop.ownerId,
          ownerName: shop.ownerName,
          ownerEmail: shop.ownerEmail,
          ownerPhone: shop.ownerPhone,
          logoUrl: shop.logoUrl,
          registrationProofUrl: shop.registrationProofUrl,
          status: status,
          statusReason: reason,
          createdAt: shop.createdAt,
          subscription: shop.subscription,
        );
      }).toList();
      emit(state.copyWith(shops: updated));
    });
  }
}
