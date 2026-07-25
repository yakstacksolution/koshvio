import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:get_it/get_it.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/sync_cubit.dart';
import 'features/inventory/domain/services/stock_reconciler.dart';
import 'features/inventory/data/repositories/inventory_ledger_repository_impl.dart';
import 'features/inventory/domain/repositories/inventory_ledger_repository.dart';
import 'core/services/cloudinary_service.dart';
import 'core/services/fcm_service.dart';
import 'features/auth/data/datasources/auth_remote_data_source.dart';
import 'features/auth/data/repositories/auth_repository_impl.dart';
import 'features/auth/domain/repositories/auth_repository.dart';
import 'features/auth/domain/usecases/get_current_user.dart';
import 'features/auth/domain/usecases/send_password_reset_email.dart';
import 'features/auth/domain/usecases/sign_in_with_email.dart';
import 'features/auth/domain/usecases/sign_out.dart';
import 'features/auth/domain/usecases/sign_up_with_email.dart';
import 'features/auth/domain/usecases/update_profile.dart';
import 'features/auth/presentation/bloc/auth_bloc.dart';
import 'features/auth/presentation/bloc/profile_bloc.dart';
import 'features/shop/data/datasources/shop_remote_data_source.dart';
import 'features/shop/data/repositories/shop_repository_impl.dart';
import 'features/shop/domain/repositories/shop_repository.dart';
import 'features/shop/domain/usecases/create_shop.dart';
import 'features/shop/domain/usecases/get_user_shops.dart';
import 'features/shop/presentation/bloc/shop_bloc.dart';
import 'features/inventory/data/datasources/category_remote_data_source.dart';
import 'features/inventory/data/datasources/product_remote_data_source.dart';
import 'features/inventory/data/datasources/unit_remote_data_source.dart';
import 'features/inventory/data/repositories/category_repository_impl.dart';
import 'features/inventory/data/repositories/product_repository_impl.dart';
import 'features/inventory/data/repositories/unit_repository_impl.dart';
import 'features/inventory/domain/repositories/category_repository.dart';
import 'features/inventory/domain/repositories/product_repository.dart';
import 'features/inventory/domain/repositories/unit_repository.dart';
import 'features/inventory/presentation/bloc/category/category_bloc.dart';
import 'features/inventory/presentation/bloc/inventory_refresh_cubit.dart';
import 'features/inventory/presentation/bloc/product/product_bloc.dart';
import 'features/inventory/presentation/bloc/unit/unit_bloc.dart';
import 'features/members/data/datasources/member_remote_data_source.dart';
import 'features/members/data/repositories/member_repository_impl.dart';
import 'features/members/domain/repositories/member_repository.dart';
import 'features/members/presentation/bloc/member_bloc.dart';
import 'features/sales/data/datasources/sales_remote_data_source.dart';
import 'features/purchases/data/repositories/purchase_repository_impl.dart';
import 'features/purchases/data/datasources/purchase_remote_data_source.dart';
import 'features/purchases/domain/repositories/purchase_repository.dart';
import 'features/purchases/presentation/bloc/purchase_bloc.dart';
import 'features/sales/data/repositories/sales_repository_impl.dart';
import 'features/sales/domain/repositories/sales_repository.dart';
import 'features/sales/presentation/bloc/sales_bloc.dart';
import 'core/theme/theme_cubit.dart';
import 'features/admin/data/datasources/admin_remote_data_source.dart';
import 'features/admin/data/repositories/admin_repository_impl.dart';
import 'features/admin/domain/repositories/admin_repository.dart';
import 'features/admin/presentation/cubit/activity_cubit.dart';
import 'features/admin/presentation/cubit/admin_dashboard_cubit.dart';
import 'features/admin/presentation/cubit/admin_reports_cubit.dart';
import 'features/admin/presentation/cubit/notification_cubit.dart';
import 'features/admin/presentation/cubit/payment_cubit.dart';
import 'features/admin/presentation/cubit/shop_mgmt_cubit.dart';
import 'features/admin/presentation/cubit/subscription_cubit.dart';
import 'features/admin/presentation/cubit/user_mgmt_cubit.dart';

final sl = GetIt.instance;

void setupDependencies() {
  // Firebase
  sl.registerLazySingleton(() => FirebaseAuth.instance);
  sl.registerLazySingleton(() => FirebaseFirestore.instance);

  // Services
  sl.registerLazySingleton(() => ConnectivityService());
  sl.registerLazySingleton(
    () => SyncCubit(connectivity: sl(), firestore: sl()),
  );
  sl.registerLazySingleton(() => StockReconciler(firestore: sl()));
  sl.registerLazySingleton(() => CloudinaryService());
  sl.registerLazySingleton(
    () => FcmService(firestore: sl(), messaging: FirebaseMessaging.instance),
  );

  // Data sources
  sl.registerLazySingleton<AuthRemoteDataSource>(
    () =>
        AuthRemoteDataSourceImpl(auth: sl(), firestore: sl(), cloudinary: sl()),
  );

  // Repositories
  sl.registerLazySingleton<AuthRepository>(() => AuthRepositoryImpl(sl()));
  sl.registerLazySingleton<ShopRepository>(
    () => ShopRepositoryImpl(
      ShopRemoteDataSourceImpl(auth: sl(), firestore: sl(), cloudinary: sl()),
    ),
  );
  sl.registerLazySingleton<UnitRepository>(
    () => UnitRepositoryImpl(UnitRemoteDataSourceImpl(firestore: sl())),
  );
  sl.registerLazySingleton<CategoryRepository>(
    () => CategoryRepositoryImpl(CategoryRemoteDataSourceImpl(firestore: sl())),
  );
  sl.registerLazySingleton<ProductRepository>(
    () => ProductRepositoryImpl(
      ProductRemoteDataSourceImpl(
        firestore: sl(),
        auth: sl(),
        cloudinary: sl(),
      ),
    ),
  );
  sl.registerLazySingleton<InventoryLedgerRepository>(
    () => InventoryLedgerRepositoryImpl(
      firestore: sl(),
      auth: sl(),
      connectivity: sl(),
    ),
  );
  sl.registerLazySingleton<MemberRepository>(
    () => MemberRepositoryImpl(MemberRemoteDataSourceImpl(firestore: sl())),
  );
  sl.registerLazySingleton<SalesRepository>(
    () => SalesRepositoryImpl(
      SalesRemoteDataSourceImpl(
        firestore: sl(),
        auth: sl(),
        connectivity: sl(),
      ),
    ),
  );
  sl.registerLazySingleton<PurchaseRepository>(
    () => PurchaseRepositoryImpl(
      PurchaseRemoteDataSourceImpl(
        firestore: sl(),
        auth: sl(),
        connectivity: sl(),
      ),
    ),
  );

  // Use cases
  sl.registerLazySingleton(() => SignInWithEmail(sl()));
  sl.registerLazySingleton(() => SignUpWithEmail(sl()));
  sl.registerLazySingleton(() => SignOut(sl()));
  sl.registerLazySingleton(() => GetCurrentUser(sl()));
  sl.registerLazySingleton(() => SendPasswordResetEmail(sl()));
  sl.registerLazySingleton(() => UpdateProfile(sl()));
  sl.registerLazySingleton(() => CreateShop(sl()));
  sl.registerLazySingleton(() => GetUserShops(sl()));

  // BLoC
  sl.registerFactory(
    () => AuthBloc(
      signInWithEmail: sl(),
      signUpWithEmail: sl(),
      signOut: sl(),
      getCurrentUser: sl(),
      sendPasswordResetEmail: sl(),
    ),
  );
  sl.registerFactory(() => ProfileBloc(updateProfile: sl()));
  // Singleton so the active shop selection is shared across the whole app.
  sl.registerLazySingleton(
    () => ShopBloc(createShop: sl(), getUserShops: sl(), repository: sl()),
  );

  // Inventory blocs.
  sl.registerLazySingleton(() => InventoryRefreshCubit());
  sl.registerFactory(() => UnitBloc(repository: sl()));
  sl.registerFactory(() => CategoryBloc(repository: sl()));
  sl.registerFactory(() => ProductBloc(repository: sl()));
  sl.registerFactory(() => MemberBloc(repository: sl()));
  sl.registerFactory(() => SalesBloc(repository: sl()));
  sl.registerFactory(() => PurchaseBloc(repository: sl()));

  // ── Theme ──────────────────────────────────────────────────────────────────
  // Singleton so the chosen theme mode is shared across the whole app.
  sl.registerLazySingleton(() => ThemeCubit());

  // ── Admin panel ─────────────────────────────────────────────────────────────
  sl.registerLazySingleton<AdminRepository>(
    () => AdminRepositoryImpl(
      AdminRemoteDataSource(firestore: sl(), auth: sl(), cloudinary: sl()),
    ),
  );
  sl.registerFactory(() => AdminDashboardCubit(sl()));
  sl.registerFactory(() => AdminReportsCubit(sl()));
  sl.registerFactory(() => ShopMgmtCubit(sl()));
  sl.registerFactory(() => UserMgmtCubit(sl()));
  sl.registerFactory(() => SubscriptionCubit(sl()));
  sl.registerFactory(() => PaymentCubit(sl()));
  sl.registerFactory(() => ActivityCubit(sl()));
  sl.registerFactory(() => NotificationCubit(sl()));
}
