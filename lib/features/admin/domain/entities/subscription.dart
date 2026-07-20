import 'package:equatable/equatable.dart';

enum SubscriptionStatus { active, expired, pending, none }

/// Subscription state stored on a business document.
class BusinessSubscription extends Equatable {
  const BusinessSubscription({
    this.planId,
    this.planLabel,
    this.startsAt,
    this.expiresAt,
    this.status = SubscriptionStatus.none,
    this.lastPaymentId,
  });

  final String? planId;
  final String? planLabel;
  final DateTime? startsAt;
  final DateTime? expiresAt;
  final SubscriptionStatus status;
  final String? lastPaymentId;

  static SubscriptionStatus statusFromString(String? value) => switch (value) {
    'active' => SubscriptionStatus.active,
    'expired' => SubscriptionStatus.expired,
    'pending' => SubscriptionStatus.pending,
    _ => SubscriptionStatus.none,
  };

  /// Recomputes the effective status against [now] (expiry may have lapsed
  /// since the stored value was written).
  SubscriptionStatus effectiveStatus(DateTime now) {
    if (status == SubscriptionStatus.pending) return SubscriptionStatus.pending;
    if (expiresAt == null) return SubscriptionStatus.none;
    return expiresAt!.isAfter(now)
        ? SubscriptionStatus.active
        : SubscriptionStatus.expired;
  }

  int? daysRemaining(DateTime now) => expiresAt?.difference(now).inDays;

  @override
  List<Object?> get props => [
    planId,
    planLabel,
    startsAt,
    expiresAt,
    status,
    lastPaymentId,
  ];
}
