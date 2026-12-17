import '../../auth/domain/entities/user_entity.dart';
import '../../booking/domain/entities/booking_entity.dart';
import '../../court/domain/entities/court_entity.dart';
import '../presentation/bloc/transactions_cubit.dart';
import 'derive_transaction_status.dart';

/// Số liệu tổng quan cho Quản trị viên — tính trên app từ dữ liệu đã tải.
class AdminDashboardStats {
  final int players;
  final int owners;
  final int pendingOwners;
  final int lockedUsers;
  final int visibleCourts;
  final int hiddenCourts;
  final int transactions;
  final int collected;
  final int refunded;
  final int refundIssues;
  final int failedPayments;

  /// Số ca đã thanh toán theo 7 ngày gần nhất (ngày tạo lượt đặt), cũ → mới.
  final List<(String, int)> last7Days;

  const AdminDashboardStats({
    required this.players,
    required this.owners,
    required this.pendingOwners,
    required this.lockedUsers,
    required this.visibleCourts,
    required this.hiddenCourts,
    required this.transactions,
    required this.collected,
    required this.refunded,
    required this.refundIssues,
    required this.failedPayments,
    required this.last7Days,
  });

  factory AdminDashboardStats.compute({
    required List<UserEntity> users,
    required int pendingOwners,
    required List<CourtEntity> courts,
    required List<BookingEntity> bookings,
    DateTime? nowUtc,
  }) {
    var collected = 0, refunded = 0, issues = 0, failed = 0;
    final perDay = <String, int>{};
    for (final b in bookings) {
      final status = deriveTransactionStatus(b);
      if (status == TransactionStatus.failed) {
        failed++;
        continue;
      }
      collected += b.pricePerSlot;
      if (status == TransactionStatus.refunded) refunded += b.pricePerSlot;
      if (status == TransactionStatus.refundPending || status == TransactionStatus.refundFailed) issues++;
      final vn = b.createdAt.toUtc().add(const Duration(hours: 7));
      final key = '${vn.day.toString().padLeft(2, '0')}/${vn.month.toString().padLeft(2, '0')}';
      perDay[key] = (perDay[key] ?? 0) + 1;
    }
    final todayVn = (nowUtc ?? DateTime.now().toUtc()).add(const Duration(hours: 7));
    final days = [
      for (var i = 6; i >= 0; i--)
        () {
          final d = todayVn.subtract(Duration(days: i));
          final key = '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}';
          return (key, perDay[key] ?? 0);
        }(),
    ];
    return AdminDashboardStats(
      players: users.where((u) => u.role == UserRole.user).length,
      owners: users.where((u) => u.role == UserRole.owner).length,
      pendingOwners: pendingOwners,
      lockedUsers: users.where((u) => u.status == UserStatus.locked).length,
      visibleCourts: courts.where((c) => !c.isHidden).length,
      hiddenCourts: courts.where((c) => c.isHidden).length,
      transactions: bookings.length,
      collected: collected,
      refunded: refunded,
      refundIssues: issues,
      failedPayments: failed,
      last7Days: days,
    );
  }
}
