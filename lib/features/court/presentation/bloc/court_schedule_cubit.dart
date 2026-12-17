import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/court_entity.dart';
import '../../domain/entities/day_schedule.dart';
import '../../domain/usecases/update_court_schedule_usecase.dart';

part 'court_schedule_state.dart';

/// Số giờ của 1 ca — ngày mở cửa phải đủ dài cho ít nhất 1 ca.
const _slotHours = 2;

/// TASK-031 — màn "Giờ hoạt động", khớp mockup `court schedule config.png`.
/// Sửa cục bộ trong state, chỉ ghi Firestore 1 lần khi bấm "Lưu thay đổi".
/// Gồm lịch theo từng ngày trong tuần (giờ mở/đóng riêng từng ngày) và danh
/// sách ngày nghỉ đặc biệt.
class CourtScheduleCubit extends Cubit<CourtScheduleState> {
  final String courtId;
  final UpdateCourtScheduleUseCase updateCourtScheduleUseCase;

  CourtScheduleCubit({
    required CourtEntity court,
    required this.updateCourtScheduleUseCase,
  }) : courtId = court.id,
       super(
         CourtScheduleState(
           schedule: court.weeklySchedule,
           closedDates: [...court.closedDates]..sort(),
         ),
       );

  void toggleDay(Weekday day) {
    final current = state.schedule[day]!;
    _updateDay(day, current.copyWith(isOpen: !current.isOpen));
  }

  void setOpenTime(Weekday day, String time) {
    _updateDay(day, state.schedule[day]!.copyWith(openTime: time));
  }

  void setCloseTime(Weekday day, String time) {
    _updateDay(day, state.schedule[day]!.copyWith(closeTime: time));
  }

  void _updateDay(Weekday day, DaySchedule updated) {
    emit(
      state.copyWith(
        schedule: {...state.schedule, day: updated},
        clearError: true,
      ),
    );
  }

  /// [dateKey] dạng `yyyy-MM-dd`.
  void addClosedDate(String dateKey) {
    if (state.closedDates.contains(dateKey)) return;
    emit(
      state.copyWith(
        closedDates: [...state.closedDates, dateKey]..sort(),
        clearError: true,
      ),
    );
  }

  void removeClosedDate(String dateKey) {
    emit(
      state.copyWith(
        closedDates: state.closedDates.where((d) => d != dateKey).toList(),
        clearError: true,
      ),
    );
  }

  /// Ngày mở cửa phải có giờ đóng sau giờ mở ít nhất 1 ca (2 tiếng) —
  /// trả về câu báo lỗi, hoặc null nếu hợp lệ.
  String? validate() {
    for (final entry in state.schedule.entries) {
      final day = entry.value;
      if (!day.isOpen) continue;
      final open = int.parse(day.openTime.split(':')[0]);
      final close = int.parse(day.closeTime.split(':')[0]);
      if (close - open < _slotHours) {
        return 'Giờ đóng cửa phải sau giờ mở ít nhất $_slotHours tiếng (1 ca)';
      }
    }
    return null;
  }

  /// `true` khi lưu thành công — trang gọi nên `Navigator.pop(context, true)`.
  Future<bool> save() async {
    final error = validate();
    if (error != null) {
      emit(state.copyWith(errorMessage: error));
      return false;
    }
    emit(state.copyWith(saving: true, clearError: true));
    final result = await updateCourtScheduleUseCase(
      UpdateCourtScheduleParams(
        courtId: courtId,
        weeklySchedule: state.schedule,
        closedDates: state.closedDates,
      ),
    );
    return result.fold(
      (failure) {
        emit(state.copyWith(saving: false, errorMessage: failure.message));
        return false;
      },
      (_) {
        emit(state.copyWith(saving: false));
        return true;
      },
    );
  }
}
