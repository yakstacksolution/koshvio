import 'package:equatable/equatable.dart';

enum PaymentStatus { pending, approved, rejected }

PaymentStatus paymentStatusFromString(String? value) => switch (value) {
  'approved' => PaymentStatus.approved,
  'rejected' => PaymentStatus.rejected,
  _ => PaymentStatus.pending,
};

extension PaymentStatusX on PaymentStatus {
  String get wire => name;
  String get label => switch (this) {
    PaymentStatus.pending => 'Pending',
    PaymentStatus.approved => 'Approved',
    PaymentStatus.rejected => 'Rejected',
  };
}

/// A client-submitted subscription payment proof awaiting admin review.
class SubscriptionPayment extends Equatable {
  const SubscriptionPayment({
    required this.id,
    required this.businessId,
    this.shopId,
    this.type = 'subscription',
    this.businessName,
    required this.planId,
    this.planLabel,
    required this.amount,
    this.proofUrl,
    required this.status,
    this.remarks,
    this.submittedBy,
    required this.submittedAt,
    this.reviewedAt,
  });

  final String id;
  final String businessId;
  final String? shopId;
  final String type;
  final String? businessName;
  final String planId;
  final String? planLabel;
  final double amount;
  final String? proofUrl;
  final PaymentStatus status;
  final String? remarks;
  final String? submittedBy;
  final DateTime submittedAt;
  final DateTime? reviewedAt;

  @override
  List<Object?> get props => [
    id,
    businessId,
    shopId,
    type,
    businessName,
    planId,
    planLabel,
    amount,
    proofUrl,
    status,
    remarks,
    submittedBy,
    submittedAt,
    reviewedAt,
  ];
}
