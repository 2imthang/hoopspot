import 'package:equatable/equatable.dart';
import 'booking_display_status.dart';
import 'booking_entity.dart';

/// Số liệu tóm tắt cho Chủ sân trong 1 tháng (theo ngày chơi `date`).
///
/// Tính ngay trên app từ danh sách booking đã tải (không cần backend):
/// - Doanh thu = tiền thật sự giữ lại: ca đã xác nhận / đã chơi, cộng ca
///   khách tự hủy sát giờ (< 6 tiếng, `not_eligible` → không hoàn tiền).
///   Ca đã hoàn tiền, đang chờ hoàn, hoặc chưa thanh toán thì không tính.
/// - Ca đã bán = số ca đóng góp vào doanh thu ở trên.
/// - Ca sắp tới = ca đã xác nhận, chưa tới giờ kết thúc (mọi tháng).
class OwnerRevenueStats extends Equatable {
  final int revenue;
  final int paidSlots;
  final int upcomingSlots;

  const OwnerRevenueStats({
    required this.revenue,
    required this.paidSlots,
    required this.upcomingSlots,
  });

  static const empty = OwnerRevenueStats(revenue: 0, paidSlots: 0, upcomingSlots: 0);

  /// [monthKey] dạng `yyyy-MM`, so với tiền tố của `booking.date`.
  factory OwnerRevenueStats.compute(
    Iterable<BookingEntity> bookings, {
    required String monthKey,
    DateTime? nowUtc,
  }) {
    var revenue = 0;
    var paidSlots = 0;
    var upcomingSlots = 0;
    for (final booking in bookings) {
      final status = booking.displayStatus(nowUtc);
      if (status == BookingDisplayStatus.confirmed) upcomingSlots++;
      if (!booking.date.startsWith(monthKey)) continue;
      if (isKeptMoney(booking, status)) {
        revenue += booking.pricePerSlot;
        paidSlots++;
      }
    }
    return OwnerRevenueStats(
      revenue: revenue,
      paidSlots: paidSlots,
      upcomingSlots: upcomingSlots,
    );
  }

  static bool isKeptMoney(BookingEntity booking, BookingDisplayStatus status) {
    switch (status) {
      case BookingDisplayStatus.confirmed:
      case BookingDisplayStatus.completed:
        return true;
      case BookingDisplayStatus.cancelled:
        return booking.refundStatus == RefundStatusValue.notEligible;
      case BookingDisplayStatus.awaitingPayment:
      case BookingDisplayStatus.expired:
      case BookingDisplayStatus.refunded:
      case BookingDisplayStatus.refundProcessing:
        return false;
    }
  }

  /// `yyyy-MM` của tháng hiện tại theo giờ VN.
  static String currentMonthKey([DateTime? nowUtc]) {
    final vn = (nowUtc ?? DateTime.now().toUtc()).add(const Duration(hours: 7));
    return '${vn.year}-${vn.month.toString().padLeft(2, '0')}';
  }

  @override
  List<Object?> get props => [revenue, paidSlots, upcomingSlots];
}
