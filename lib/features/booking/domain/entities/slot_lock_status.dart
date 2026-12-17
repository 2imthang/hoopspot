/// Trạng thái của 1 khoá ca (`slotLocks/{courtId}_{date}_{timeSlot}`).
///
/// - `pendingPayment`: đang giữ chỗ chờ thanh toán (hết hạn sau 10 phút).
/// - `confirmed`: đã thanh toán — Worker ghi khi nhận IPN thành công.
/// - `cancelled`: đã nhả — thanh toán thất bại, khách hủy hoặc hủy do mưa.
/// - `blocked`: Chủ sân tự khoá ca không cho đặt.
///
/// Quy tắc phải khớp với Worker (`workers/.../src/slotLocks.ts`).
enum SlotLockStatus { pendingPayment, confirmed, cancelled, blocked }

SlotLockStatus? slotLockStatusOf(String? raw) {
  for (final s in SlotLockStatus.values) {
    if (s.name == raw) return s;
  }
  return null;
}

/// Ca có đang bị chiếm (không đặt được) hay không.
bool isSlotLockActive({
  required String? status,
  required DateTime? expiresAt,
  required DateTime now,
}) {
  switch (slotLockStatusOf(status)) {
    case SlotLockStatus.confirmed:
    case SlotLockStatus.blocked:
      return true;
    case SlotLockStatus.pendingPayment:
      return expiresAt != null && expiresAt.isAfter(now);
    case SlotLockStatus.cancelled:
    case null:
      return false;
  }
}
