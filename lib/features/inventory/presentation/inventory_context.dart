import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../shop/presentation/bloc/shop_bloc.dart';
import '../../shop/presentation/bloc/shop_state.dart';

/// Resolves the active shop's businessId + shopId for inventory scoping.
class InventoryContext {
  final String businessId;
  final String shopId;
  final String shopName;

  const InventoryContext({
    required this.businessId,
    required this.shopId,
    required this.shopName,
  });

  bool get isValid => shopId.isNotEmpty;

  static InventoryContext of(BuildContext context) {
    final ShopState state = context.read<ShopBloc>().state;
    final shop = state.activeShop;
    return InventoryContext(
      businessId: shop?.businessId ?? '',
      shopId: shop?.id ?? '',
      shopName: shop?.name ?? '',
    );
  }
}
