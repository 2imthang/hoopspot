import 'package:flutter_test/flutter_test.dart';
import 'package:hoop_spot/features/booking/domain/entities/booking_display_status.dart';
import 'package:hoop_spot/features/booking/domain/entities/booking_entity.dart';
import 'package:hoop_spot/features/booking/domain/entities/owner_revenue_stats.dart';

/// Trạng thái hiển thị (Chờ thanh toán / Hết hạn / Hoàn thành...) và số
/// liệu doanh thu Chủ sân — cả 2 suy ra từ dữ liệu booking + "bây giờ".
void main() {
  // Ca 18:00-20:00 ngày 20/09/2026 giờ VN = 11:00-13:00 UTC.
  final beforeSlot = DateTime.utc(2026, 9, 20, 10);
  final afterSlot = DateTime.utc(2026, 9, 20, 14);

  BookingEntity booking({
    required BookingStatus status,
    String date = '2026-09-20',
    DateTime? expiresAt,
    String? refundStatus,
    int price = 200000,
  }) {
    return BookingEntity(
      id: 'b1',
      userId: 'u1',
      userName: 'Test User',
      courtId: 'c1',
      ownerId: 'o1',
      date: date,
      timeSlot: '18:00-20:00',
      pricePerSlot: price,
      status: status,
      expiresAt: expiresAt,
      createdAt: DateTime.utc(2026, 9, 1),
      refundStatus: refundStatus,
    );
  }

  group('displayStatus', () {
    test('pendingPayment còn hạn giữ chỗ -> Chờ thanh toán', () {
      final b = booking(
        status: BookingStatus.pendingPayment,
        expiresAt: beforeSlot.add(const Duration(minutes: 5)),
      );
      expect(b.displayStatus(beforeSlot), BookingDisplayStatus.awaitingPayment);
    });

    test('pendingPayment quá 10 phút -> Hết hạn', () {
      final b = booking(
        status: BookingStatus.pendingPayment,
        expiresAt: beforeSlot.subtract(const Duration(minutes: 1)),
      );
      expect(b.displayStatus(beforeSlot), BookingDisplayStatus.expired);
    });

    test('confirmed chưa tới giờ kết thúc -> Đã xác nhận', () {
      final b = booking(status: BookingStatus.confirmed);
      expect(b.displayStatus(beforeSlot), BookingDisplayStatus.confirmed);
    });

    test('confirmed đã qua giờ kết thúc -> Hoàn thành', () {
      final b = booking(status: BookingStatus.confirmed);
      expect(b.displayStatus(afterSlot), BookingDisplayStatus.completed);
    });

    test('cancelled + refunded -> Đã hoàn tiền, còn lại -> Đã hủy', () {
      expect(
        booking(status: BookingStatus.cancelled, refundStatus: 'refunded').displayStatus(afterSlot),
        BookingDisplayStatus.refunded,
      );
      expect(
        booking(status: BookingStatus.cancelled, refundStatus: 'not_eligible').displayStatus(afterSlot),
        BookingDisplayStatus.cancelled,
      );
    });
  });

  group('OwnerRevenueStats', () {
    test('chỉ tính tiền thật sự giữ lại trong đúng tháng', () {
      final bookings = [
        booking(status: BookingStatus.confirmed, price: 500000), // sắp tới, tính
        booking(status: BookingStatus.cancelled, refundStatus: 'not_eligible', price: 300000), // hủy sát giờ, tính
        booking(status: BookingStatus.cancelled, refundStatus: 'refunded', price: 700000), // đã hoàn, không tính
        booking(status: BookingStatus.cancelled, price: 900000), // thanh toán lỗi, không tính
        booking(
          status: BookingStatus.pendingPayment,
          expiresAt: beforeSlot.add(const Duration(minutes: 5)),
          price: 400000,
        ), // chưa trả tiền, không tính
        booking(status: BookingStatus.confirmed, date: '2026-10-01', price: 100000), // tháng khác
      ];
      final stats = OwnerRevenueStats.compute(bookings, monthKey: '2026-09', nowUtc: beforeSlot);
      expect(stats.revenue, 800000);
      expect(stats.paidSlots, 2);
      expect(stats.upcomingSlots, 2); // 2 ca confirmed chưa diễn ra (kể cả tháng sau)
    });

    test('currentMonthKey dùng giờ VN (23h UTC ngày 30/9 đã là tháng 10 ở VN)', () {
      expect(OwnerRevenueStats.currentMonthKey(DateTime.utc(2026, 9, 30, 23)), '2026-10');
    });
  });
}
