import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/court_entity.dart';
import '../../domain/entities/day_schedule.dart';
import '../../domain/repositories/court_repository.dart';
import '../datasources/court_remote_datasource.dart';

class CourtRepositoryImpl implements CourtRepository {
  final CourtRemoteDataSource remoteDataSource;

  const CourtRepositoryImpl(this.remoteDataSource);

  @override
  Future<Either<Failure, CourtEntity>> createCourt({
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required List<String> imageUrls,
    required int pricePerSlot,
    required List<String> amenities,
    required String phone,
    required bool isOutdoor,
  }) async {
    try {
      final court = await remoteDataSource.createCourt(
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
        imageUrls: imageUrls,
        pricePerSlot: pricePerSlot,
        amenities: amenities,
        phone: phone,
        isOutdoor: isOutdoor,
      );
      return Right(court);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, CourtEntity>> updateCourt({
    required String courtId,
    required String name,
    required String address,
    required double latitude,
    required double longitude,
    required List<String> imageUrls,
    required int pricePerSlot,
    required List<String> amenities,
    required String phone,
    required bool isOutdoor,
  }) async {
    try {
      final court = await remoteDataSource.updateCourt(
        courtId: courtId,
        name: name,
        address: address,
        latitude: latitude,
        longitude: longitude,
        imageUrls: imageUrls,
        pricePerSlot: pricePerSlot,
        amenities: amenities,
        phone: phone,
        isOutdoor: isOutdoor,
      );
      return Right(court);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> deleteCourt(String courtId) async {
    try {
      await remoteDataSource.deleteCourt(courtId);
      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, CourtEntity>> updateCourtSchedule({
    required String courtId,
    required Map<Weekday, DaySchedule> weeklySchedule,
    required List<String> closedDates,
  }) async {
    try {
      final court = await remoteDataSource.updateCourtSchedule(
        courtId: courtId,
        weeklySchedule: weeklySchedule,
        closedDates: closedDates,
      );
      return Right(court);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<CourtEntity>>> getOwnerCourts() async {
    try {
      final courts = await remoteDataSource.getOwnerCourts();
      return Right(courts);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, CourtEntity>> getCourtById(String courtId) async {
    try {
      final court = await remoteDataSource.getCourtById(courtId);
      return Right(court);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<CourtEntity>>> getVisibleCourts() async {
    try {
      final courts = await remoteDataSource.getVisibleCourts();
      return Right(courts);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<CourtEntity>>> getAllCourts() async {
    try {
      final courts = await remoteDataSource.getAllCourts();
      return Right(courts);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, void>> setCourtHidden({
    required String courtId,
    required bool isHidden,
  }) async {
    try {
      await remoteDataSource.setCourtHidden(courtId: courtId, isHidden: isHidden);
      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }
}
