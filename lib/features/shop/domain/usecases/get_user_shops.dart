import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../../../core/usecases/usecase.dart';
import '../entities/shop_entity.dart';
import '../repositories/shop_repository.dart';

class GetUserShops implements UseCase<List<ShopEntity>, NoParams> {
  final ShopRepository repository;

  GetUserShops(this.repository);

  @override
  Future<Either<Failure, List<ShopEntity>>> call(NoParams params) async {
    return repository.getUserShops();
  }
}
