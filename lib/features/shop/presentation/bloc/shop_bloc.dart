import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/shop_entity.dart';
import '../../domain/repositories/shop_repository.dart';
import '../../domain/usecases/create_shop.dart';
import '../../domain/usecases/get_user_shops.dart';
import 'shop_event.dart';
import 'shop_state.dart';

class ShopBloc extends Bloc<ShopEvent, ShopState> {
  final CreateShop createShop;
  final GetUserShops getUserShops;
  final ShopRepository repository;

  ShopBloc({
    required this.createShop,
    required this.getUserShops,
    required this.repository,
  }) : super(const ShopState()) {
    on<LoadUserShopsRequested>(_onLoadUserShops);
    on<CreateShopRequested>(_onCreateShop);
    on<UpdateShopRequested>(_onUpdateShop);
    on<SelectShopRequested>(_onSelectShop);
    on<ShopsReset>((event, emit) => emit(const ShopState()));
  }

  Future<void> _onLoadUserShops(
    LoadUserShopsRequested event,
    Emitter<ShopState> emit,
  ) async {
    emit(state.copyWith(status: ShopStatus.loading));

    final result = await getUserShops(NoParams());

    await result.fold(
      (failure) async {
        emit(
          state.copyWith(
            status: ShopStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (shops) async {
        // Restore the persisted active shop; fall back to the first shop.
        final activeIdResult = await repository.getActiveShopId();
        final savedId = activeIdResult.getOrElse(() => null);

        final activeShopId = shops.any((s) => s.id == savedId)
            ? savedId
            : (shops.isNotEmpty ? shops.first.id : null);

        emit(
          state.copyWith(
            status: ShopStatus.loaded,
            shops: shops,
            activeShopId: activeShopId,
          ),
        );
      },
    );
  }

  Future<void> _onCreateShop(
    CreateShopRequested event,
    Emitter<ShopState> emit,
  ) async {
    emit(state.copyWith(status: ShopStatus.creating));

    final result = await createShop(
      CreateShopParams(
        name: event.name,
        category: event.category,
        shopType: event.shopType,
        address: event.address,
        registrationNumber: event.registrationNumber,
        logoUrl: event.logoUrl,
      ),
    );

    await result.fold(
      (failure) async {
        emit(
          state.copyWith(
            status: ShopStatus.failure,
            errorMessage: failure.message,
          ),
        );
      },
      (shop) async {
        final shops = [shop, ...state.shops];

        // First shop becomes the active one automatically.
        var activeShopId = state.activeShopId;
        if (activeShopId == null || state.shops.isEmpty) {
          activeShopId = shop.id;
          await repository.setActiveShop(shop.id);
        }

        emit(
          state.copyWith(
            status: ShopStatus.created,
            shops: shops,
            activeShopId: activeShopId,
          ),
        );
        emit(state.copyWith(status: ShopStatus.loaded));
      },
    );
  }

  Future<void> _onUpdateShop(
    UpdateShopRequested event,
    Emitter<ShopState> emit,
  ) async {
    emit(state.copyWith(status: ShopStatus.updating));

    final result = await repository.updateShop(
      shopId: event.shopId,
      data: {
        'name': event.name,
        'category': event.category,
        'shop_type': event.shopType,
        'address': event.address,
        'registration_number': event.registrationNumber,
        'logo_url': event.logoUrl,
      },
    );

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: ShopStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (_) {
        final shops = state.shops.map((shop) {
          if (shop.id != event.shopId) return shop;
          return ShopEntity(
            id: shop.id,
            businessId: shop.businessId,
            name: event.name,
            category: event.category,
            shopType: event.shopType,
            address: event.address,
            registrationNumber: event.registrationNumber,
            logoUrl: event.logoUrl,
            userId: shop.userId,
            createdAt: shop.createdAt,
            updatedAt: DateTime.now(),
          );
        }).toList();

        emit(state.copyWith(status: ShopStatus.updated, shops: shops));
        emit(state.copyWith(status: ShopStatus.loaded));
      },
    );
  }

  Future<void> _onSelectShop(
    SelectShopRequested event,
    Emitter<ShopState> emit,
  ) async {
    if (event.shopId == state.activeShopId) return;

    final previousId = state.activeShopId;

    // Optimistic switch for instant UI feedback.
    emit(state.copyWith(status: ShopStatus.loaded, activeShopId: event.shopId));

    final result = await repository.setActiveShop(event.shopId);

    result.fold(
      (failure) => emit(
        state.copyWith(
          status: ShopStatus.failure,
          activeShopId: previousId,
          errorMessage: failure.message,
        ),
      ),
      (_) {},
    );
  }
}
