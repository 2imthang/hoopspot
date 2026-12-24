import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../auth/domain/repositories/auth_repository.dart';

class CountPendingOwnersUseCase implements UseCase<int, NoParams> {
  final AuthRepository repository;

  const CountPendingOwnersUseCase(this.repository);

  @override
  Future<Either<Failure, int>> call(NoParams params) {
    return repository.countPendingOwners();
  }
}
