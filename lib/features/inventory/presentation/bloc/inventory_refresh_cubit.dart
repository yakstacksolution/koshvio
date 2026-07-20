import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class InventoryRefreshState extends Equatable {
  const InventoryRefreshState({this.shopId, this.version = 0});

  final String? shopId;
  final int version;

  @override
  List<Object?> get props => [shopId, version];
}

class InventoryRefreshCubit extends Cubit<InventoryRefreshState> {
  InventoryRefreshCubit() : super(const InventoryRefreshState());

  void productsChanged(String shopId) {
    emit(InventoryRefreshState(shopId: shopId, version: state.version + 1));
  }
}
