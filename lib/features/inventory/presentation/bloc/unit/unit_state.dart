import 'package:equatable/equatable.dart';

import '../../../domain/entities/unit_entity.dart';

enum UnitStatus { initial, loading, loaded, saving, success, failure }

class UnitState extends Equatable {
  final UnitStatus status;
  final List<UnitEntity> units;
  final String? errorMessage;

  const UnitState({
    this.status = UnitStatus.initial,
    this.units = const [],
    this.errorMessage,
  });

  List<UnitEntity> get activeUnits =>
      units.where((u) => u.active).toList(growable: false);

  UnitState copyWith({
    UnitStatus? status,
    List<UnitEntity>? units,
    String? errorMessage,
  }) {
    return UnitState(
      status: status ?? this.status,
      units: units ?? this.units,
      errorMessage: errorMessage,
    );
  }

  @override
  List<Object?> get props => [status, units, errorMessage];
}
