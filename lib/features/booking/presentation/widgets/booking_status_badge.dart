import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/entities/booking_display_status.dart';
import '../../domain/entities/booking_entity.dart';

/// TASK-039 — trước đây Booking History và Owner Bookings mỗi trang tự
/// định nghĩa 1 bản `_StatusBadge` giống hệt nhau (copy-paste), gộp lại
/// đây theo DRY. Admin's Giao dịch (TASK-035) hiển thị trạng thái suy ra
/// từ [BookingEntity] chứ không phải chính nó (`TransactionStatus`) nên
/// vẫn giữ badge riêng ở `transactions_page.dart`, chỉ dùng chung màu qua
/// [AppColors].
///
/// Nhãn đi theo [BookingDisplayStatus] (không phải `status` thô) để đơn quá
/// 10 phút chưa trả tiền hiện "Hết hạn" và đơn đã chơi xong hiện
/// "Hoàn thành" thay vì treo mãi ở "Chờ xác nhận"/"Đã xác nhận".
class BookingStatusBadge extends StatelessWidget {
  final BookingEntity booking;

  const BookingStatusBadge({super.key, required this.booking});

  static String labelOf(BookingDisplayStatus status) => switch (status) {
    BookingDisplayStatus.awaitingPayment => 'Chờ thanh toán',
    BookingDisplayStatus.expired => 'Hết hạn',
    BookingDisplayStatus.confirmed => 'Đã xác nhận',
    BookingDisplayStatus.completed => 'Hoàn thành',
    BookingDisplayStatus.cancelled => 'Đã hủy',
    BookingDisplayStatus.refunded => 'Đã hoàn tiền',
    BookingDisplayStatus.refundProcessing => 'Đang xử lý hoàn tiền',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = booking.displayStatus();
    final color = switch (status) {
      BookingDisplayStatus.awaitingPayment => AppColors.warningFg(context),
      BookingDisplayStatus.expired => theme.colorScheme.onSurfaceVariant,
      BookingDisplayStatus.confirmed => AppColors.successFg(context),
      BookingDisplayStatus.completed => theme.colorScheme.primary,
      BookingDisplayStatus.cancelled => theme.colorScheme.error,
      BookingDisplayStatus.refunded => AppColors.infoFg(context),
      BookingDisplayStatus.refundProcessing => AppColors.warningFg(context),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        labelOf(status),
        style: theme.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}
