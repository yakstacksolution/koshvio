import 'package:equatable/equatable.dart';

abstract class UnitEvent extends Equatable {
  const UnitEvent();

  @override
  List<Object?> get props => [];
}

class LoadUnitsRequested extends UnitEvent {
  final String shopId;
  const LoadUnitsRequested(this.shopId);

  @override
  List<Object?> get props => [shopId];
}

class AddUnitRequested extends UnitEvent {
  final String businessId;
  final String shopId;
  final String name;
  final String shortName;

  const AddUnitRequested({
    required this.businessId,
    required this.shopId,
    required this.name,
    required this.shortName,
  });

  @override
  List<Object?> get props => [businessId, shopId, name, shortName];
}

class UpdateUnitRequested extends UnitEvent {
  final String unitId;
  final String name;
  final String shortName;

  const UpdateUnitRequested({
    required this.unitId,
    required this.name,
    required this.shortName,
  });

  @override
  List<Object?> get props => [unitId, name, shortName];
}

class ToggleUnitActiveRequested extends UnitEvent {
  final String unitId;
  final bool active;
  const ToggleUnitActiveRequested(this.unitId, this.active);

  @override
  List<Object?> get props => [unitId, active];
}

class DeleteUnitRequested extends UnitEvent {
  final String unitId;
  const DeleteUnitRequested(this.unitId);

  @override
  List<Object?> get props => [unitId];
}
