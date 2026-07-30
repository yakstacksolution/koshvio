import 'package:equatable/equatable.dart';

/// Unit for a subscription plan's duration. Supports short units (minute/hour/
/// day) for trials/testing alongside the usual monthly plans.
enum PlanDurationUnit { minute, hour, day, month }

/// A configurable subscription plan. Duration is expressed as a [durationValue]
/// of a [durationUnit] (e.g. 2 minutes, 3 months).
class SubscriptionPlan extends Equatable {
  const SubscriptionPlan({
    required this.id,
    required this.label,
    required this.durationValue,
    required this.durationUnit,
    required this.price,
    this.currency = 'Rs.',
    this.active = true,
    this.sortOrder = 0,
  });

  final String id;
  final String label;
  final int durationValue;
  final PlanDurationUnit durationUnit;
  final double price;
  final String currency;
  final bool active;
  final int sortOrder;

  /// Legacy convenience: whole months when the plan is month-based, else 0.
  /// Kept so month-keyed code paths (price migration) keep working.
  int get durationMonths =>
      durationUnit == PlanDurationUnit.month ? durationValue : 0;

  /// Human label like "2 minutes" / "1 month".
  String get durationLabel => planDurationLabel(durationValue, durationUnit);

  /// The expiry computed by adding this plan's duration to [base].
  DateTime expiryFrom(DateTime base) =>
      addPlanDuration(base, durationValue, durationUnit);

  SubscriptionPlan copyWith({
    String? label,
    double? price,
    bool? active,
    int? durationValue,
    PlanDurationUnit? durationUnit,
  }) {
    return SubscriptionPlan(
      id: id,
      label: label ?? this.label,
      durationValue: durationValue ?? this.durationValue,
      durationUnit: durationUnit ?? this.durationUnit,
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
    durationValue,
    durationUnit,
    price,
    currency,
    active,
    sortOrder,
  ];
}

/// Adds a plan duration to [base] with full `DateTime` precision. Months use
/// calendar arithmetic (clamped to a valid day); shorter units use [Duration].
DateTime addPlanDuration(DateTime base, int value, PlanDurationUnit unit) {
  switch (unit) {
    case PlanDurationUnit.minute:
      return base.add(Duration(minutes: value));
    case PlanDurationUnit.hour:
      return base.add(Duration(hours: value));
    case PlanDurationUnit.day:
      return base.add(Duration(days: value));
    case PlanDurationUnit.month:
      return addMonthsClamped(base, value);
  }
}

DateTime addMonthsClamped(DateTime date, int months) {
  final targetMonth = date.month - 1 + months;
  final year = date.year + targetMonth ~/ 12;
  final month = targetMonth % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  final day = date.day.clamp(1, lastDay);
  return date.isUtc
      ? DateTime.utc(
          year,
          month,
          day,
          date.hour,
          date.minute,
          date.second,
          date.millisecond,
          date.microsecond,
        )
      : DateTime(
          year,
          month,
          day,
          date.hour,
          date.minute,
          date.second,
          date.millisecond,
          date.microsecond,
        );
}

String planDurationLabel(int value, PlanDurationUnit unit) {
  final name = switch (unit) {
    PlanDurationUnit.minute => 'minute',
    PlanDurationUnit.hour => 'hour',
    PlanDurationUnit.day => 'day',
    PlanDurationUnit.month => 'month',
  };
  return '$value $name${value == 1 ? '' : 's'}';
}

PlanDurationUnit planDurationUnitFromString(String? raw) {
  switch (raw) {
    case 'minute':
      return PlanDurationUnit.minute;
    case 'hour':
      return PlanDurationUnit.hour;
    case 'day':
      return PlanDurationUnit.day;
    default:
      return PlanDurationUnit.month;
  }
}

String planDurationUnitToString(PlanDurationUnit unit) => unit.name;
