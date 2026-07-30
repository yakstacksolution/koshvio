import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/activity_log.dart';
import '../entities/admin_notification.dart';
import '../entities/admin_shop.dart';
import '../entities/platform_user.dart';
import '../entities/subscription_payment.dart';
import '../entities/subscription_plan.dart';
import '../services/admin_analytics.dart';

/// Bundle of raw platform data used to build dashboard/report analytics.
class PlatformSnapshot {
  const PlatformSnapshot({
    required this.shops,
    required this.userCount,
    required this.sales,
    required this.purchases,
  });

  final List<AdminShop> shops;
  final int userCount;
  final List<SaleSummary> sales;
  final List<PurchaseSummary> purchases;
}

class QrPaymentConfig {
  const QrPaymentConfig({this.qrUrl, this.instructions});
  final String? qrUrl;
  final String? instructions;
}

abstract class AdminRepository {
  Future<Either<Failure, PlatformSnapshot>> loadSnapshot();
  Future<Either<Failure, PlatformSnapshot>> loadDashboardSnapshot();

  Future<Either<Failure, List<AdminShop>>> getShops();
  Future<Either<Failure, List<AdminShop>>> getSubscriptionShops();
  Future<Either<Failure, int>> getUserCount();
  Future<Either<Failure, List<SaleSummary>>> getSales();
  Future<Either<Failure, List<PurchaseSummary>>> getPurchases();

  Future<Either<Failure, Unit>> updateShopStatus({
    required String shopId,
    required ShopAccessStatus status,
    String? reason,
  });

  Future<Either<Failure, List<PlatformUser>>> getUsers();

  // Subscriptions
  Future<Either<Failure, List<SubscriptionPlan>>> getPlans();
  Future<Either<Failure, Unit>> savePlan(SubscriptionPlan plan);
  Future<Either<Failure, SubscriptionPlan>> createPlan(SubscriptionPlan plan);

  // Payments
  Future<Either<Failure, List<SubscriptionPayment>>> getPayments();
  Future<Either<Failure, Unit>> reviewPayment({
    required SubscriptionPayment payment,
    required bool approve,
    String? remarks,
  });
  Future<Either<Failure, QrPaymentConfig>> getQrConfig();
  Future<Either<Failure, Unit>> saveQrConfig({
    String? qrImagePath,
    String? instructions,
  });

  // Activity + notifications
  Future<Either<Failure, List<ActivityLog>>> getActivityLogs();
  Future<Either<Failure, List<AdminNotification>>> getNotifications();
}
