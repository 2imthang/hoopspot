part of 'court_schedule_cubit.dart';

class CourtScheduleState extends Equatable {
  final Map<Weekday, DaySchedule> schedule;

  /// Ngày nghỉ đặc biệt (`yyyy-MM-dd`), đã sắp xếp tăng dần.
  final List<String> closedDates;
  final bool saving;
  final String? errorMessage;

  const CourtScheduleState({
    required this.schedule,
    this.closedDates = const [],
    this.saving = false,
    this.errorMessage,
  });

  CourtScheduleState copyWith({
    Map<Weekday, DaySchedule>? schedule,
    List<String>? closedDates,
    bool? saving,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CourtScheduleState(
      schedule: schedule ?? this.schedule,
      closedDates: closedDates ?? this.closedDates,
      saving: saving ?? this.saving,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  List<Object?> get props => [schedule, closedDates, saving, errorMessage];
}
