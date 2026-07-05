import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../domain/repositories/unit_repository.dart';
import 'unit_event.dart';
import 'unit_state.dart';

class UnitBloc extends Bloc<UnitEvent, UnitState> {
  final UnitRepository repository;
  String? _shopId;

  UnitBloc({required this.repository}) : super(const UnitState()) {
    on<LoadUnitsRequested>(_onLoad);
    on<AddUnitRequested>(_onAdd);
    on<UpdateUnitRequested>(_onUpdate);
    on<ToggleUnitActiveRequested>(_onToggle);
    on<DeleteUnitRequested>(_onDelete);
  }

  Future<void> _onLoad(LoadUnitsRequested e, Emitter<UnitState> emit) async {
    _shopId = e.shopId;
    emit(state.copyWith(status: UnitStatus.loading));
    final result = await repository.getUnits(e.shopId);
    result.fold(
      (f) => emit(
        state.copyWith(status: UnitStatus.failure, errorMessage: f.message),
      ),
      (units) => emit(state.copyWith(status: UnitStatus.loaded, units: units)),
    );
  }

  Future<void> _reload(Emitter<UnitState> emit) async {
    if (_shopId == null) return;
    final result = await repository.getUnits(_shopId!);
    result.fold(
      (f) => emit(
        state.copyWith(status: UnitStatus.failure, errorMessage: f.message),
      ),
      (units) => emit(state.copyWith(status: UnitStatus.success, units: units)),
    );
  }

  Future<void> _onAdd(AddUnitRequested e, Emitter<UnitState> emit) async {
    emit(state.copyWith(status: UnitStatus.saving));
    final result = await repository.addUnit(
      businessId: e.businessId,
      shopId: e.shopId,
      name: e.name,
      shortName: e.shortName,
    );
    await result.fold(
      (f) async => emit(
        state.copyWith(status: UnitStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onUpdate(UpdateUnitRequested e, Emitter<UnitState> emit) async {
    emit(state.copyWith(status: UnitStatus.saving));
    final result = await repository.updateUnit(e.unitId, {
      'name': e.name,
      'short_name': e.shortName,
    });
    await result.fold(
      (f) async => emit(
        state.copyWith(status: UnitStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onToggle(
    ToggleUnitActiveRequested e,
    Emitter<UnitState> emit,
  ) async {
    final result = await repository.updateUnit(e.unitId, {'active': e.active});
    await result.fold(
      (f) async => emit(
        state.copyWith(status: UnitStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }

  Future<void> _onDelete(DeleteUnitRequested e, Emitter<UnitState> emit) async {
    final result = await repository.deleteUnit(e.unitId);
    await result.fold(
      (f) async => emit(
        state.copyWith(status: UnitStatus.failure, errorMessage: f.message),
      ),
      (_) async => _reload(emit),
    );
  }
}
