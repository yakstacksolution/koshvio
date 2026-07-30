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
    on<RenewSubscriptionRequested>(_onRenewSubscription);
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
        // Restore the persisted active shop; otherwise use the first approved
        // shop. Pending shops stay visible in the list but are not selectable.
        final activeIdResult = await repository.getActiveShopId();
        final savedId = activeIdResult.getOrElse(() => null);

        final savedShop = _firstShopWhere(shops, (shop) => shop.id == savedId);
        final fallbackShop = _firstShopWhere(shops, (shop) => shop.isActive);
        final activeShopId = savedShop?.isActive == true
            ? savedShop!.id
            : fallbackShop?.id;

        emit(
          state.copyWith(
            status: ShopStatus.loaded,
            shops: shops,
            activeShopId: activeShopId,
            clearActiveShop: activeShopId == null,
          ),
        );
        if (activeShopId != null && activeShopId != savedId) {
          await repository.setActiveShop(activeShopId);
        }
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
        phone: event.phone,
        registrationNumber: event.registrationNumber,
        panVatNumber: event.panVatNumber,
        logoUrl: event.logoUrl,
        registrationProofPath: event.registrationProofPath,
        plan: event.plan,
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

        var activeShopId = state.activeShopId;
        if (shop.isActive && (activeShopId == null || state.shops.isEmpty)) {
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
        'phone': event.phone,
        'registration_number': event.registrationNumber,
        'pan_vat_number': event.panVatNumber,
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
            phone: event.phone,
            registrationNumber: event.registrationNumber,
            panVatNumber: event.panVatNumber,
            logoUrl: event.logoUrl,
            userId: shop.userId,
            createdAt: shop.createdAt,
            updatedAt: DateTime.now(),
            status: shop.status,
            statusReason: shop.statusReason,
            registrationProofUrl: shop.registrationProofUrl,
            subscription: shop.subscription,
            memberRole: shop.memberRole,
            memberPermissions: shop.memberPermissions,
            memberActive: shop.memberActive,
          );
        }).toList();

        emit(state.copyWith(status: ShopStatus.updated, shops: shops));
        emit(state.copyWith(status: ShopStatus.loaded));
      },
    );
  }

  Future<void> _onRenewSubscription(
    RenewSubscriptionRequested event,
    Emitter<ShopState> emit,
  ) async {
    emit(state.copyWith(status: ShopStatus.creating));

    final result = await repository.submitSubscriptionRenewal(
      shop: event.shop,
      proofPath: event.proofPath,
      plan: event.plan,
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
      (_) async {
        emit(state.copyWith(status: ShopStatus.renewalSubmitted));
        add(const LoadUserShopsRequested());
      },
    );
  }

  Future<void> _onSelectShop(
    SelectShopRequested event,
    Emitter<ShopState> emit,
  ) async {
    if (event.shopId == state.activeShopId) return;

    ShopEntity? selectedShop;
    for (final shop in state.shops) {
      if (shop.id == event.shopId) {
        selectedShop = shop;
        break;
      }
    }
    if (selectedShop == null) return;
    if (!selectedShop.isActive) {
      emit(
        state.copyWith(
          status: ShopStatus.selectionBlocked,
          errorMessage: selectedShop.status == 'pending'
              ? 'Please wait to verify your shop.'
              : 'This shop is not available right now.',
        ),
      );
      emit(state.copyWith(status: ShopStatus.loaded, errorMessage: null));
      return;
    }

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

ShopEntity? _firstShopWhere(
  List<ShopEntity> shops,
  bool Function(ShopEntity shop) test,
) {
  for (final shop in shops) {
    if (test(shop)) return shop;
  }
  return null;
}
