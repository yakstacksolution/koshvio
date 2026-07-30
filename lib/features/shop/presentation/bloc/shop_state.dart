import 'package:equatable/equatable.dart';

import '../../domain/entities/shop_entity.dart';

enum ShopStatus {
  initial,
  loading,
  creating,
  updating,
  loaded,
  created,
  renewalSubmitted,
  updated,
  selectionBlocked,
  failure,
}

class ShopState extends Equatable {
  final ShopStatus status;
  final List<ShopEntity> shops;
  final String? activeShopId;
  final String? errorMessage;

  const ShopState({
    this.status = ShopStatus.initial,
    this.shops = const [],
    this.activeShopId,
    this.errorMessage,
  });

  /// The shop currently selected to drive app data.
  ShopEntity? get activeShop {
    if (shops.isEmpty) return null;
    ShopEntity? selectedShop;
    for (final shop in shops) {
      if (shop.id == activeShopId) {
        selectedShop = shop;
        if (shop.isActive) return shop;
        break;
      }
    }
    for (final shop in shops) {
      if (shop.isActive) return shop;
    }
    return selectedShop ?? shops.first;
  }

  bool get hasShops => shops.isNotEmpty;

  ShopState copyWith({
    ShopStatus? status,
    List<ShopEntity>? shops,
    String? activeShopId,
    String? errorMessage,
    bool clearActiveShop = false,
  }) {
    return ShopState(
      status: status ?? this.status,
      shops: shops ?? this.shops,
      activeShopId: clearActiveShop ? null : activeShopId ?? this.activeShopId,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, shops, activeShopId, errorMessage];
}
