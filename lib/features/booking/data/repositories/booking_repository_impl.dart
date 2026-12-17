import 'package:dartz/dartz.dart';
import '../../../../core/error/exceptions.dart';
import '../../../../core/error/failures.dart';
import '../../domain/entities/booking_entity.dart';
import '../../domain/entities/slot_lock_status.dart';
import '../../domain/repositories/booking_repository.dart';
import '../datasources/booking_refund_remote_datasource.dart';
import '../datasources/booking_remote_datasource.dart';

class BookingRepositoryImpl implements BookingRepository {
  final BookingRemoteDataSource remoteDataSource;
  final BookingRefundRemoteDataSource refundRemoteDataSource;

  const BookingRepositoryImpl(this.remoteDataSource, this.refundRemoteDataSource);

  @override
  Future<Either<Failure, BookingEntity>> createBooking({
    required String courtId,
    required String ownerId,
    required String date,
    required String timeSlot,
    required int pricePerSlot,
  }) async {
    try {
      final booking = await remoteDataSource.createBooking(
        courtId: courtId,
        ownerId: ownerId,
        date: date,
        timeSlot: timeSlot,
        pricePerSlot: pricePerSlot,
      );
      return Right(booking);
    } on SlotUnavailableException {
      return const Left(SlotUnavailableFailure());
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Map<String, SlotLockStatus>>> getBookedSlots({
    required String courtId,
    required String date,
  }) async {
    try {
      final bookedSlots = await remoteDataSource.getBookedSlots(
        courtId: courtId,
        date: date,
      );
      return Right(bookedSlots);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, Unit>> setSlotBlocked({
    required String courtId,
    required String date,
    required String timeSlot,
    required bool blocked,
  }) async {
    try {
      await remoteDataSource.setSlotBlocked(
        courtId: courtId,
        date: date,
        timeSlot: timeSlot,
        blocked: blocked,
      );
      return const Right(unit);
    } on SlotUnavailableException {
      return const Left(SlotUnavailableFailure());
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Stream<List<BookingEntity>> watchBookingsStatus(List<String> bookingIds) {
    return remoteDataSource.watchBookingsStatus(bookingIds);
  }

  @override
  Stream<List<BookingEntity>> watchMyBookings(String userId) {
    return remoteDataSource.watchMyBookings(userId);
  }

  @override
  Future<Either<Failure, void>> cancelBooking({
    required String userId,
    required String bookingId,
  }) async {
    try {
      await refundRemoteDataSource.cancelBooking(userId: userId, bookingId: bookingId);
      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<BookingEntity>>> getOwnerCourtBookings(
    String courtId,
  ) async {
    try {
      final bookings = await remoteDataSource.getOwnerCourtBookings(courtId);
      return Right(bookings);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Stream<List<BookingEntity>> watchOwnerBookings(String ownerId) {
    return remoteDataSource.watchOwnerBookings(ownerId);
  }

  @override
  Future<Either<Failure, void>> rainCancelBooking({
    required String ownerId,
    required String bookingId,
  }) async {
    try {
      await refundRemoteDataSource.rainCancelBooking(ownerId: ownerId, bookingId: bookingId);
      return const Right(null);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }

  @override
  Future<Either<Failure, List<BookingEntity>>> getAllTransactions() async {
    try {
      final bookings = await remoteDataSource.getAllTransactions();
      return Right(bookings);
    } on NetworkException catch (e) {
      return Left(NetworkFailure(e.message));
    } on ServerException catch (e) {
      return Left(ServerFailure(e.message));
    }
  }
}
