import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/activity_log.dart';
import '../../domain/entities/admin_notification.dart';
import '../../domain/entities/admin_shop.dart';
import '../../domain/entities/platform_user.dart';
import '../../domain/entities/subscription_payment.dart';
import '../../domain/entities/subscription_plan.dart';
import '../../domain/repositories/admin_repository.dart';
import '../../domain/services/admin_analytics.dart';
import '../datasources/admin_remote_data_source.dart';

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl(this.dataSource);

  final AdminRemoteDataSource dataSource;

  Future<Either<Failure, T>> _guard<T>(Future<T> Function() run) async {
    try {
      return Right(await run());
    } catch (e) {
      return Left(ServerFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, PlatformSnapshot>> loadSnapshot() =>
      _guard(dataSource.loadSnapshot);

  @override
  Future<Either<Failure, PlatformSnapshot>> loadDashboardSnapshot() =>
      _guard(dataSource.loadDashboardSnapshot);

  @override
  Future<Either<Failure, List<AdminShop>>> getShops() =>
      _guard(dataSource.getShops);

  @override
  Future<Either<Failure, List<AdminShop>>> getSubscriptionShops() =>
      _guard(dataSource.getSubscriptionShops);

  @override
  Future<Either<Failure, int>> getUserCount() =>
      _guard(dataSource.getUserCount);

  @override
  Future<Either<Failure, List<SaleSummary>>> getSales() =>
      _guard(dataSource.getSales);

  @override
  Future<Either<Failure, List<PurchaseSummary>>> getPurchases() =>
      _guard(dataSource.getPurchases);

  @override
  Future<Either<Failure, Unit>> updateShopStatus({
    required String shopId,
    required ShopAccessStatus status,
    String? reason,
  }) => _guard(() async {
    await dataSource.updateShopStatus(
      shopId: shopId,
      status: status,
      reason: reason,
    );
    return unit;
  });

  @override
  Future<Either<Failure, List<PlatformUser>>> getUsers() =>
      _guard(dataSource.getUsers);

  @override
  Future<Either<Failure, List<SubscriptionPlan>>> getPlans() =>
      _guard(dataSource.getPlans);

  @override
  Future<Either<Failure, Unit>> savePlan(SubscriptionPlan plan) =>
      _guard(() async {
        await dataSource.savePlan(plan);
        return unit;
      });

  @override
  Future<Either<Failure, SubscriptionPlan>> createPlan(SubscriptionPlan plan) =>
      _guard(() => dataSource.createPlan(plan));

  @override
  Future<Either<Failure, List<SubscriptionPayment>>> getPayments() =>
      _guard(dataSource.getPayments);

  @override
  Future<Either<Failure, Unit>> reviewPayment({
    required SubscriptionPayment payment,
    required bool approve,
    String? remarks,
  }) => _guard(() async {
    await dataSource.reviewPayment(
      payment: payment,
      approve: approve,
      remarks: remarks,
    );
    return unit;
  });

  @override
  Future<Either<Failure, QrPaymentConfig>> getQrConfig() =>
      _guard(dataSource.getQrConfig);

  @override
  Future<Either<Failure, Unit>> saveQrConfig({
    String? qrImagePath,
    String? instructions,
  }) => _guard(() async {
    await dataSource.saveQrConfig(
      qrImagePath: qrImagePath,
      instructions: instructions,
    );
    return unit;
  });

  @override
  Future<Either<Failure, List<ActivityLog>>> getActivityLogs() =>
      _guard(dataSource.getActivityLogs);

  @override
  Future<Either<Failure, List<AdminNotification>>> getNotifications() =>
      _guard(dataSource.getNotifications);
}
