import 'package:flutter_test/flutter_test.dart';
import 'package:hoop_spot/features/booking/domain/entities/booking_entity.dart';
import 'package:hoop_spot/features/booking/domain/entities/revenue_report.dart';
import 'package:hoop_spot/features/booking/domain/slot_rules.dart';
import 'package:hoop_spot/features/court/domain/entities/court_entity.dart';
import 'package:hoop_spot/features/court/domain/entities/day_schedule.dart';

/// Quy tắc sinh ca, báo cáo doanh thu + tỉ lệ lấp đầy của Chủ sân.
void main() {
  // 12:00 ngày 17/12/2026 giờ VN (thứ 5).
  final now = DateTime.utc(2026, 12, 17, 5);

  CourtEntity court({List<String> closed = const []}) => CourtEntity(
    id: 'c1',
    ownerId: 'o1',
    name: 'Sân A',
    address: 'Hà Nội',
    latitude: 21,
    longitude: 105,
    imageUrls: const [],
    pricePerSlot: 100000,
    amenities: const [],
    phone: '',
    isOutdoor: false,
    isHidden: false,
    weeklySchedule: {for (final d in Weekday.values) d: DaySchedule.defaultOpen},
    closedDates: closed,
    createdAt: DateTime.utc(2026, 1, 1),
  );

  BookingEntity booking(String date, BookingStatus status, {String? refund}) => BookingEntity(
    id: '$date$status',
    userId: 'u1',
    userName: 'U',
    courtId: 'c1',
    ownerId: 'o1',
    date: date,
    timeSlot: '06:00-08:00',
    pricePerSlot: 100000,
    status: status,
    expiresAt: null,
    createdAt: DateTime.utc(2026, 12, 1),
    refundStatus: refund,
  );

  group('slot rules', () {
    test('06:00-22:00 sinh 8 ca 2 tiếng', () {
      final slots = generateDaySlots('06:00', '22:00');
      expect(slots.length, 8);
      expect(slots.first, '06:00-08:00');
      expect(slots.last, '20:00-22:00');
    });

    test('khung giờ lẻ bỏ phần thừa không đủ 1 ca', () {
      expect(generateDaySlots('07:00', '10:00'), ['07:00-09:00']);
    });

    test('ca hôm nay đã bắt đầu thì coi như đã qua', () {
      final today = DateTime(2026, 12, 17);
      final noon = DateTime(2026, 12, 17, 12, 30);
      expect(isPastSlotOn(today, '12:00-14:00', noon), isTrue);
      expect(isPastSlotOn(today, '14:00-16:00', noon), isFalse);
      expect(isPastSlotOn(DateTime(2026, 12, 18), '06:00-08:00', noon), isFalse);
    });
  });

  group('RevenueReport', () {
    test('theo ngày: 14 cột, chỉ tính tiền thực giữ lại', () {
      final report = RevenueReport.compute(
        bookings: [
          booking('2026-12-16', BookingStatus.confirmed),
          booking('2026-12-16', BookingStatus.cancelled, refund: 'refunded'),
          booking('2026-12-17', BookingStatus.cancelled, refund: 'not_eligible'),
        ],
        courts: [court()],
        period: RevenuePeriod.day,
        nowUtc: now,
      );
      expect(report.buckets.length, 14);
      expect(report.totalRevenue, 200000);
      expect(report.totalSold, 2);
      // 14 ngày x 8 ca.
      expect(report.totalAvailable, 112);
      expect(report.buckets.last.label, '17/12');
    });

    test('ngày nghỉ đặc biệt không tính vào ca mở bán', () {
      final report = RevenueReport.compute(
        bookings: const [],
        courts: [court(closed: ['2026-12-17'])],
        period: RevenuePeriod.day,
        nowUtc: now,
      );
      expect(report.buckets.last.availableSlots, 0);
      expect(report.utilization, 0);
    });

    test('theo tháng: 6 cột, tháng hiện tại ở cuối', () {
      final report = RevenueReport.compute(
        bookings: [booking('2026-11-02', BookingStatus.completed)],
        courts: [court()],
        period: RevenuePeriod.month,
        nowUtc: now,
      );
      expect(report.buckets.length, 6);
      expect(report.buckets.last.label, 'T12/26');
      expect(report.buckets[4].revenue, 100000);
    });
  });
}
