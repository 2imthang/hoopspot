import '../../../../core/utils/vn_time.dart';
import 'booking_entity.dart';

/// Trạng thái HIỂN THỊ của 1 booking — suy ra từ `status` lưu trong
/// Firestore + thời gian hiện tại, không ghi ngược lại Firestore.
///
/// Lý do cần lớp này: Firestore chỉ lưu `pendingPayment`/`confirmed`/
/// `cancelled`, nhưng người dùng cần phân biệt thêm:
/// - `pendingPayment` đã quá `expiresAt` (10 phút) → slot đã nhả, coi là
///   **Hết hạn** (không còn trả tiền được nữa).
/// - `confirmed` mà giờ chơi đã kết thúc → **Hoàn thành**.
/// Cách "kiểm tra khi hiển thị" này khớp với quyết định ở CLAUDE.md: tự hủy
/// booking quá hạn bằng cách kiểm tra `expiresAt` mỗi lần đọc, không cần
/// chạy job theo lịch.
enum BookingDisplayStatus {
  awaitingPayment,
  expired,
  confirmed,
  completed,
  cancelled,
  refunded,

  /// Đã yêu cầu hủy/hoàn nhưng tiền chưa hoàn xong (VNPay từ chối hoặc chờ
  /// Quản trị viên xử lý).
  refundProcessing,
}

extension BookingDisplayStatusX on BookingEntity {
  BookingDisplayStatus displayStatus([DateTime? nowUtc]) {
    final now = nowUtc ?? DateTime.now().toUtc();
    if (refundStatus == RefundStatusValue.refundPending || refundStatus == RefundStatusValue.refundFailed) {
      return BookingDisplayStatus.refundProcessing;
    }
    switch (status) {
      case BookingStatus.pendingPayment:
        final expiry = expiresAt;
        final expired = expiry == null || !expiry.toUtc().isAfter(now);
        return expired ? BookingDisplayStatus.expired : BookingDisplayStatus.awaitingPayment;
      case BookingStatus.confirmed:
        return hasSlotEnded(now) ? BookingDisplayStatus.completed : BookingDisplayStatus.confirmed;
      case BookingStatus.completed:
        return BookingDisplayStatus.completed;
      case BookingStatus.cancelled:
        return refundStatus == RefundStatusValue.refunded
            ? BookingDisplayStatus.refunded
            : BookingDisplayStatus.cancelled;
    }
  }

  bool hasSlotEnded([DateTime? nowUtc]) =>
      !parseSlotEndUtc(date, timeSlot).isAfter(nowUtc ?? DateTime.now().toUtc());

  /// Còn trong 10 phút giữ slot, có thể quay lại thanh toán tiếp.
  bool get canResumePayment => displayStatus() == BookingDisplayStatus.awaitingPayment;
}
