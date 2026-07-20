import 'package:equatable/equatable.dart';

/// An audit-trail entry recording an admin (or auth) action.
class ActivityLog extends Equatable {
  const ActivityLog({
    required this.id,
    required this.actorUid,
    this.actorName,
    required this.action,
    required this.targetType,
    this.targetId,
    this.targetLabel,
    this.metadata,
    required this.createdAt,
  });

  final String id;
  final String actorUid;
  final String? actorName;

  /// Machine slug, e.g. `shop_blocked`, `payment_approved`, `login`.
  final String action;

  /// e.g. `shop`, `payment`, `subscription`, `auth`.
  final String targetType;
  final String? targetId;
  final String? targetLabel;
  final Map<String, dynamic>? metadata;
  final DateTime createdAt;

  @override
  List<Object?> get props => [
    id,
    actorUid,
    actorName,
    action,
    targetType,
    targetId,
    targetLabel,
    createdAt,
  ];
}
