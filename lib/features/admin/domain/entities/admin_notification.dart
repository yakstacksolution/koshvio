import 'package:equatable/equatable.dart';

/// Notification surfaced to admins/shops for platform events.
class AdminNotification extends Equatable {
  const AdminNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    this.recipientBusinessId,
    this.read = false,
    required this.createdAt,
  });

  final String id;

  /// e.g. `payment_approved`, `payment_rejected`, `subscription_expiring`,
  /// `subscription_expired`, `shop_blocked`, `shop_approved`.
  final String type;
  final String title;
  final String body;
  final String? recipientBusinessId;
  final bool read;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    type,
    title,
    body,
    recipientBusinessId,
    read,
    createdAt,
  ];
}
