import 'package:equatable/equatable.dart';
import 'pending_booking_entity.dart';

enum ChatRole { user, assistant }

/// 1 lượt trong hội thoại với Trợ lý ảo. [pendingBooking] chỉ được set trên
/// tin nhắn `assistant` khi model vừa đề xuất 1 khung giờ cụ thể — UI vẽ
/// thêm thẻ xác nhận/huỷ ngay dưới tin nhắn đó (TASK bổ sung: trợ lý ảo).
class ChatMessageEntity extends Equatable {
  final ChatRole role;
  final String text;
  final PendingBookingEntity? pendingBooking;

  /// Người dùng đã bấm xác nhận/huỷ thẻ đề xuất này rồi — ẩn 2 nút đi, chỉ
  /// hiện 1 lần, tránh bấm đặt trùng nếu cuộn lại xem lịch sử chat.
  final bool pendingBookingResolved;

  const ChatMessageEntity({
    required this.role,
    required this.text,
    this.pendingBooking,
    this.pendingBookingResolved = false,
  });

  ChatMessageEntity copyWith({bool? pendingBookingResolved}) {
    return ChatMessageEntity(
      role: role,
      text: text,
      pendingBooking: pendingBooking,
      pendingBookingResolved: pendingBookingResolved ?? this.pendingBookingResolved,
    );
  }

  @override
  List<Object?> get props => [role, text, pendingBooking, pendingBookingResolved];
}
