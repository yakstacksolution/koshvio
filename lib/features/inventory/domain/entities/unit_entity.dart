import 'package:equatable/equatable.dart';

class UnitEntity extends Equatable {
  final String id;
  final String businessId;
  final String shopId;
  final String name;
  final String shortName;
  final bool isSystem;
  final bool active;

  const UnitEntity({
    required this.id,
    required this.businessId,
    required this.shopId,
    required this.name,
    required this.shortName,
    this.isSystem = false,
    this.active = true,
  });

  @override
  List<Object?> get props => [
    id,
    businessId,
    shopId,
    name,
    shortName,
    isSystem,
    active,
  ];
}
