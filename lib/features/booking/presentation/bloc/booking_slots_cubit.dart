import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:equatable/equatable.dart';
import '../../../../core/error/failures.dart';
import '../../../../core/utils/date_key.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../domain/entities/slot_lock_status.dart';
import '../../domain/slot_rules.dart';
import '../../domain/usecases/create_booking_usecase.dart';
import '../../domain/usecases/get_booked_slots_usecase.dart';

part 'booking_slots_state.dart';

class BookingSlotsCubit extends Cubit<BookingSlotsState> {
  final CourtEntity court;
  final GetBookedSlotsUseCase getBookedSlotsUseCase;
  final CreateBookingUseCase createBookingUseCase;

  BookingSlotsCubit({
    required this.court,
    required this.getBookedSlotsUseCase,
    required this.createBookingUseCase,
  }) : super(const BookingSlotsLoading());

  Future<void> selectDate(DateTime date) async {
    emit(const BookingSlotsLoading());

    final weekday = Weekday.values[date.weekday - 1];
    final schedule = court.weeklySchedule[weekday];

    if (court.isClosedOn(formatDateKey(date))) {
      emit(BookingSlotsLoaded(date: date, allSlots: const [], takenSlots: const {}, closedNote: 'Sân nghỉ vào ngày này'));
      return;
    }
    if (schedule == null || !schedule.isOpen) {
      emit(BookingSlotsLoaded(date: date, allSlots: const [], takenSlots: const {}));
      return;
    }

    final allSlots = _generateSlots(schedule.openTime, schedule.closeTime);
    final result = await getBookedSlotsUseCase(
      GetBookedSlotsParams(courtId: court.id, date: formatDateKey(date)),
    );
    result.fold(
      (failure) => emit(BookingSlotsError(failure.message)),
      (booked) => emit(
        BookingSlotsLoaded(date: date, allSlots: allSlots, takenSlots: booked),
      ),
    );
  }

  void toggleSlot(String slot) {
    final current = state;
    if (current is! BookingSlotsLoaded || current.submitting) return;
    if (_isUnavailable(current, slot)) return;

    final selected = Set<String>.from(current.selectedSlots);
    if (!selected.remove(slot)) selected.add(slot);
    emit(current.copyWith(selectedSlots: selected, clearMessage: true));
  }

  bool _isUnavailable(BookingSlotsLoaded state, String slot) {
    if (state.takenSlots.containsKey(slot)) return true;
    if (isPastSlot(state.date, slot)) return true;
    return false;
  }

  /// A slot on today's date whose start time has already gone by — not
  /// selectable (spec: "Không cho đặt slot trong quá khứ"). Exposed so the
  /// UI can grey it out the same way it greys out booked slots.
  bool isPastSlot(DateTime date, String slot) => isPastSlotOn(date, slot);

  /// Ngày mở màn chọn ca: hôm nay nếu còn ít nhất 1 ca chưa qua giờ, nếu
  /// không (đã muộn / hôm nay đóng cửa) thì mặc định sang ngày mai — tránh
  /// mở ra 1 lưới toàn ca xám không bấm được.
  DateTime firstBookableDate([DateTime? now]) {
    final today = now ?? DateTime.now();
    final schedule = court.weeklySchedule[Weekday.values[today.weekday - 1]];
    if (schedule != null && schedule.isOpen && !court.isClosedOn(formatDateKey(today))) {
      final slots = _generateSlots(schedule.openTime, schedule.closeTime);
      final hasFutureSlot = slots.any((slot) => int.parse(slot.split(':')[0]) > today.hour);
      if (hasFutureSlot) return today;
    }
    return today.add(const Duration(days: 1));
  }

  Future<void> confirmBooking() async {
    final current = state;
    if (current is! BookingSlotsLoaded || current.selectedSlots.isEmpty) return;

    emit(current.copyWith(submitting: true, clearMessage: true));

    final dateKey = formatDateKey(current.date);
    final selectedSlotsSnapshot = current.selectedSlots.toList();
    final failedSlots = <String>{};
    final createdBookingIds = <String>[];
    // Mỗi slot tạo booking riêng (cho phép thành công 1 phần) — nhưng nếu
    // lý do thất bại KHÔNG phải "slot vừa bị người khác đặt" (vd sân bị ẩn
    // giữa chừng — functional-spec 4.4), phải hiện đúng message đó thay vì
    // che đi bằng câu chung chung ở dưới.
    String? distinctFailureMessage;
    for (final slot in current.selectedSlots) {
      final result = await createBookingUseCase(
        CreateBookingParams(
          courtId: court.id,
          ownerId: court.ownerId,
          date: dateKey,
          timeSlot: slot,
          pricePerSlot: court.pricePerSlot,
        ),
      );
      result.fold(
        (failure) {
          failedSlots.add(slot);
          if (failure is! SlotUnavailableFailure) {
            distinctFailureMessage = failure.message;
          }
        },
        (booking) => createdBookingIds.add(booking.id),
      );
    }

    final refreshed = await getBookedSlotsUseCase(
      GetBookedSlotsParams(courtId: court.id, date: dateKey),
    );

    refreshed.fold(
      (failure) => emit(BookingSlotsError(failure.message)),
      (booked) {
        if (failedSlots.isEmpty) {
          emit(
            current.copyWith(
              takenSlots: booked,
              selectedSlots: const {},
              submitting: false,
              success: true,
              createdBookingIds: createdBookingIds,
              confirmedTimeSlots: selectedSlotsSnapshot,
            ),
          );
        } else {
          emit(
            current.copyWith(
              takenSlots: booked,
              selectedSlots: current.selectedSlots.difference(failedSlots),
              submitting: false,
              message:
                  distinctFailureMessage ??
                  'Khung giờ vừa được đặt, vui lòng chọn khung giờ khác',
            ),
          );
        }
      },
    );
  }

  List<String> _generateSlots(String openTime, String closeTime) =>
      generateDaySlots(openTime, closeTime);
}

/// `yyyy-MM-dd`, matches how `BookingEntity.date`/`slotLocks` are keyed.
String formatDateKey(DateTime date) => dateKeyOf(date);
