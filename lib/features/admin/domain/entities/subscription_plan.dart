import 'package:equatable/equatable.dart';

/// A configurable subscription plan (1 / 3 / 6 / 12 months).
class SubscriptionPlan extends Equatable {
  const SubscriptionPlan({
    required this.id,
    required this.label,
    required this.durationMonths,
    required this.price,
    this.currency = 'Rs.',
    this.active = true,
    this.sortOrder = 0,
  });

  final String id;
  final String label;
  final int durationMonths;
  final double price;
  final String currency;
  final bool active;
  final int sortOrder;

  SubscriptionPlan copyWith({String? label, double? price, bool? active}) {
    return SubscriptionPlan(
      id: id,
      label: label ?? this.label,
      durationMonths: durationMonths,
      price: price ?? this.price,
      currency: currency,
      active: active ?? this.active,
      sortOrder: sortOrder,
    );
  }

  @override
  List<Object?> get props => [
    id,
    label,
    durationMonths,
    price,
    currency,
    active,
    sortOrder,
  ];
}
