import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../../court/domain/usecases/get_owner_courts_usecase.dart';
import '../../domain/entities/booking_entity.dart';
import '../../domain/entities/revenue_report.dart';

class OwnerRevenueState extends Equatable {
  final bool loading;
  final String? error;
  final RevenuePeriod period;
  final String? courtId;
  final List<CourtEntity> courts;
  final RevenueReport report;

  const OwnerRevenueState({
    this.loading = true,
    this.error,
    this.period = RevenuePeriod.day,
    this.courtId,
    this.courts = const [],
    this.report = const RevenueReport([]),
  });

  @override
  List<Object?> get props => [loading, error, period, courtId, courts, report.buckets.length, report.totalRevenue];
}

/// Màn "Thống kê doanh thu" của Chủ sân: doanh thu + tỉ lệ lấp đầy theo
/// ngày / tuần / tháng, lọc theo từng sân.
class OwnerRevenueCubit extends Cubit<OwnerRevenueState> {
  final List<BookingEntity> bookings;
  final GetOwnerCourtsUseCase getOwnerCourtsUseCase;

  OwnerRevenueCubit({required this.bookings, required this.getOwnerCourtsUseCase})
    : super(const OwnerRevenueState());

  Future<void> load() async {
    final result = await getOwnerCourtsUseCase(const NoParams());
    result.fold(
      (failure) => emit(OwnerRevenueState(loading: false, error: failure.message)),
      (courts) => _recompute(courts: courts),
    );
  }

  void setPeriod(RevenuePeriod period) => _recompute(period: period);

  void setCourt(String? courtId) => _recompute(courtId: courtId, clearCourt: courtId == null);

  void _recompute({
    List<CourtEntity>? courts,
    RevenuePeriod? period,
    String? courtId,
    bool clearCourt = false,
  }) {
    final allCourts = courts ?? state.courts;
    final p = period ?? state.period;
    final selected = clearCourt ? null : (courtId ?? state.courtId);
    final report = RevenueReport.compute(
      bookings: bookings.where((b) => selected == null || b.courtId == selected),
      courts: allCourts.where((c) => selected == null || c.id == selected),
      period: p,
    );
    emit(OwnerRevenueState(loading: false, period: p, courtId: selected, courts: allCourts, report: report));
  }
}
