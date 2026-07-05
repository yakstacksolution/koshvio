import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/category_entity.dart';
import '../../domain/repositories/category_repository.dart';
import '../datasources/category_remote_data_source.dart';

class CategoryRepositoryImpl implements CategoryRepository {
  final CategoryRemoteDataSource remoteDataSource;

  CategoryRepositoryImpl(this.remoteDataSource);

  String _msg(Object e) => e.toString().replaceFirst('Exception: ', '');

  @override
  Future<Either<Failure, List<CategoryEntity>>> getCategories(
    String shopId,
  ) async {
    try {
      return Right(await remoteDataSource.getCategories(shopId));
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, CategoryEntity>> addCategory({
    required String businessId,
    required String shopId,
    required String name,
  }) async {
    try {
      final cat = await remoteDataSource.addCategory(
        businessId: businessId,
        shopId: shopId,
        name: name,
      );
      return Right(cat);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> updateCategory(
    String categoryId,
    Map<String, dynamic> data,
  ) async {
    try {
      await remoteDataSource.updateCategory(categoryId, data);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }

  @override
  Future<Either<Failure, void>> deleteCategory(String categoryId) async {
    try {
      await remoteDataSource.deleteCategory(categoryId);
      return const Right(null);
    } catch (e) {
      return Left(ServerFailure(_msg(e)));
    }
  }
}
