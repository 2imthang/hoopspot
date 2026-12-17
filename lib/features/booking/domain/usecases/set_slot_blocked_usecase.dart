import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/usecase/usecase.dart';
import '../repositories/booking_repository.dart';

/// Chủ sân chủ động khoá 1 ca không cho khách đặt (bảo trì, giải đấu riêng…)
/// hoặc mở lại ca đã khoá.
class SetSlotBlockedUseCase implements UseCase<Unit, SetSlotBlockedParams> {
  final BookingRepository repository;

  const SetSlotBlockedUseCase(this.repository);

  @override
  Future<Either<Failure, Unit>> call(SetSlotBlockedParams params) {
    return repository.setSlotBlocked(
      courtId: params.courtId,
      date: params.date,
      timeSlot: params.timeSlot,
      blocked: params.blocked,
    );
  }
}

class SetSlotBlockedParams extends Equatable {
  final String courtId;
  final String date;
  final String timeSlot;
  final bool blocked;

  const SetSlotBlockedParams({
    required this.courtId,
    required this.date,
    required this.timeSlot,
    required this.blocked,
  });

  @override
  List<Object?> get props => [courtId, date, timeSlot, blocked];
}
