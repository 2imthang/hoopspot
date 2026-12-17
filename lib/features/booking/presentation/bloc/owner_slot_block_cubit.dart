import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/date_key.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../domain/entities/slot_lock_status.dart';
import '../../domain/slot_rules.dart';
import '../../domain/usecases/get_booked_slots_usecase.dart';
import '../../domain/usecases/set_slot_blocked_usecase.dart';

class OwnerSlotBlockState extends Equatable {
  final DateTime date;
  final bool loading;
  final List<String> allSlots;
  final Map<String, SlotLockStatus> takenSlots;

  /// Ca đang gửi yêu cầu khoá/mở (hiện vòng xoay trên ô đó).
  final String? busySlot;
  final String? message;

  const OwnerSlotBlockState({
    required this.date,
    this.loading = true,
    this.allSlots = const [],
    this.takenSlots = const {},
    this.busySlot,
    this.message,
  });

  OwnerSlotBlockState copyWith({
    DateTime? date,
    bool? loading,
    List<String>? allSlots,
    Map<String, SlotLockStatus>? takenSlots,
    String? busySlot,
    String? message,
  }) {
    return OwnerSlotBlockState(
      date: date ?? this.date,
      loading: loading ?? this.loading,
      allSlots: allSlots ?? this.allSlots,
      takenSlots: takenSlots ?? this.takenSlots,
      busySlot: busySlot,
      message: message,
    );
  }

  @override
  List<Object?> get props => [date, loading, allSlots, takenSlots, busySlot, message];
}

/// Màn "Khoá khung giờ" của Chủ sân: chạm ca trống để khoá (khách không đặt
/// được), chạm ca đang khoá để mở lại. Ca khách đã đặt/đang giữ chỗ chỉ xem.
class OwnerSlotBlockCubit extends Cubit<OwnerSlotBlockState> {
  final CourtEntity court;
  final GetBookedSlotsUseCase getBookedSlotsUseCase;
  final SetSlotBlockedUseCase setSlotBlockedUseCase;

  OwnerSlotBlockCubit({
    required this.court,
    required this.getBookedSlotsUseCase,
    required this.setSlotBlockedUseCase,
  }) : super(OwnerSlotBlockState(date: DateTime.now()));

  Future<void> selectDate(DateTime date) async {
    emit(OwnerSlotBlockState(date: date));
    final schedule = court.weeklySchedule[Weekday.values[date.weekday - 1]];
    if (schedule == null || !schedule.isOpen || court.isClosedOn(dateKeyOf(date))) {
      emit(state.copyWith(loading: false, allSlots: const []));
      return;
    }
    final result = await getBookedSlotsUseCase(
      GetBookedSlotsParams(courtId: court.id, date: dateKeyOf(date)),
    );
    result.fold(
      (failure) => emit(state.copyWith(loading: false, message: failure.message)),
      (taken) => emit(
        state.copyWith(
          loading: false,
          allSlots: generateDaySlots(schedule.openTime, schedule.closeTime),
          takenSlots: taken,
        ),
      ),
    );
  }

  Future<void> toggle(String slot) async {
    if (state.busySlot != null || isPastSlotOn(state.date, slot)) return;
    final status = state.takenSlots[slot];
    final block = status == null;
    if (!block && status != SlotLockStatus.blocked) return; // ca của khách
    emit(state.copyWith(busySlot: slot));
    final result = await setSlotBlockedUseCase(
      SetSlotBlockedParams(courtId: court.id, date: dateKeyOf(state.date), timeSlot: slot, blocked: block),
    );
    final refreshed = await getBookedSlotsUseCase(
      GetBookedSlotsParams(courtId: court.id, date: dateKeyOf(state.date)),
    );
    final message = result.fold(
      (failure) => failure is SlotUnavailableFailure
          ? 'Ca này vừa có khách giữ chỗ, không khoá được'
          : failure.message,
      (_) => block ? 'Đã khoá ca $slot' : 'Đã mở lại ca $slot',
    );
    emit(state.copyWith(takenSlots: refreshed.getOrElse(() => state.takenSlots), message: message));
  }
}
