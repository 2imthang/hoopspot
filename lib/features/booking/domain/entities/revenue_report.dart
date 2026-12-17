import '../../../court/domain/entities/court_entity.dart';
import '../slot_rules.dart';
import 'booking_display_status.dart';
import 'booking_entity.dart';
import 'owner_revenue_stats.dart';

/// Gom doanh thu theo ngày / tuần / tháng.
enum RevenuePeriod { day, week, month }

/// 1 cột trên biểu đồ doanh thu.
class RevenueBucket {
  final String label;
  final int revenue;
  final int soldSlots;

  /// Tổng số ca sân mở bán trong khoảng này (theo lịch hoạt động, trừ ngày
  /// nghỉ đặc biệt) — mẫu số của tỉ lệ lấp đầy.
  final int availableSlots;

  const RevenueBucket(this.label, this.revenue, this.soldSlots, this.availableSlots);

  double get utilization => availableSlots == 0 ? 0 : soldSlots / availableSlots;
}

/// Báo cáo doanh thu của Chủ sân, tính ngay trên app từ booking + lịch sân.
/// Doanh thu & "ca đã bán" dùng cùng quy tắc với [OwnerRevenueStats].
class RevenueReport {
  final List<RevenueBucket> buckets;

  const RevenueReport(this.buckets);

  int get totalRevenue => buckets.fold(0, (sum, b) => sum + b.revenue);
  int get totalSold => buckets.fold(0, (sum, b) => sum + b.soldSlots);
  int get totalAvailable => buckets.fold(0, (sum, b) => sum + b.availableSlots);
  double get utilization => totalAvailable == 0 ? 0 : totalSold / totalAvailable;

  /// Số cột: 14 ngày, 8 tuần hoặc 6 tháng gần nhất (tính cả hiện tại).
  static const bucketCount = {RevenuePeriod.day: 14, RevenuePeriod.week: 8, RevenuePeriod.month: 6};

  factory RevenueReport.compute({
    required Iterable<BookingEntity> bookings,
    required Iterable<CourtEntity> courts,
    required RevenuePeriod period,
    DateTime? nowUtc,
  }) {
    final now = nowUtc ?? DateTime.now().toUtc();
    final vn = now.add(const Duration(hours: 7));
    final today = DateTime.utc(vn.year, vn.month, vn.day);
    final ranges = _ranges(today, period);
    final buckets = <RevenueBucket>[];
    for (final (label, start, end) in ranges) {
      var revenue = 0;
      var sold = 0;
      for (final b in bookings) {
        final d = DateTime.parse('${b.date}T00:00:00Z');
        if (d.isBefore(start) || !d.isBefore(end)) continue;
        if (!OwnerRevenueStats.isKeptMoney(b, b.displayStatus(now))) continue;
        revenue += b.pricePerSlot;
        sold++;
      }
      buckets.add(RevenueBucket(label, revenue, sold, _availableSlots(courts, start, end)));
    }
    return RevenueReport(buckets);
  }

  static List<(String, DateTime, DateTime)> _ranges(DateTime today, RevenuePeriod period) {
    String two(int n) => n.toString().padLeft(2, '0');
    final count = bucketCount[period]!;
    return switch (period) {
      RevenuePeriod.day => [
        for (var i = count - 1; i >= 0; i--)
          () {
            final d = today.subtract(Duration(days: i));
            return ('${two(d.day)}/${two(d.month)}', d, d.add(const Duration(days: 1)));
          }(),
      ],
      RevenuePeriod.week => [
        for (var i = count - 1; i >= 0; i--)
          () {
            final monday = today.subtract(Duration(days: today.weekday - 1 + 7 * i));
            return ('${two(monday.day)}/${two(monday.month)}', monday, monday.add(const Duration(days: 7)));
          }(),
      ],
      RevenuePeriod.month => [
        for (var i = count - 1; i >= 0; i--)
          () {
            final first = DateTime.utc(today.year, today.month - i);
            return ('T${first.month}/${first.year % 100}', first, DateTime.utc(first.year, first.month + 1));
          }(),
      ],
    };
  }

  static int _availableSlots(Iterable<CourtEntity> courts, DateTime start, DateTime end) {
    var total = 0;
    for (var d = start; d.isBefore(end); d = d.add(const Duration(days: 1))) {
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      for (final court in courts) {
        // Ngày trước khi sân được tạo không tính là "mở bán".
        if (d.isBefore(DateTime.utc(court.createdAt.year, court.createdAt.month, court.createdAt.day))) {
          continue;
        }
        final schedule = court.weeklySchedule[Weekday.values[d.weekday - 1]];
        if (schedule == null || !schedule.isOpen || court.isClosedOn(key)) continue;
        total += generateDaySlots(schedule.openTime, schedule.closeTime).length;
      }
    }
    return total;
  }
}
