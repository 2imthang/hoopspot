import 'package:equatable/equatable.dart';
import 'assistant_court_card.dart';
import 'pending_booking_entity.dart';

enum ChatRole { user, assistant }

/// 1 lượt trong hội thoại với Trợ lý ảo. [pendingBooking] chỉ được set trên
/// tin nhắn `assistant` khi model vừa đề xuất khung giờ cụ thể — UI vẽ thêm
/// thẻ xác nhận/huỷ ngay dưới tin nhắn đó. [courts] là các thẻ sân kết quả.
class ChatMessageEntity extends Equatable {
  final ChatRole role;
  final String text;
  final PendingBookingEntity? pendingBooking;
  final List<AssistantCourtCard> courts;

  /// Tin nhắn báo lỗi (mất mạng, quá giới hạn, dịch vụ AI lỗi) — UI tô màu
  /// lỗi và hiện nút "Thử lại".
  final bool isError;

  /// Người dùng đã bấm xác nhận/huỷ thẻ đề xuất này rồi — ẩn 2 nút đi, chỉ
  /// hiện 1 lần, tránh bấm đặt trùng nếu cuộn lại xem lịch sử chat.
  final bool pendingBookingResolved;

  const ChatMessageEntity({
    required this.role,
    required this.text,
    this.pendingBooking,
    this.courts = const [],
    this.isError = false,
    this.pendingBookingResolved = false,
  });

  ChatMessageEntity copyWith({bool? pendingBookingResolved}) {
    return ChatMessageEntity(
      role: role,
      text: text,
      pendingBooking: pendingBooking,
      courts: courts,
      isError: isError,
      pendingBookingResolved: pendingBookingResolved ?? this.pendingBookingResolved,
    );
  }

  @override
  List<Object?> get props => [role, text, pendingBooking, courts, isError, pendingBookingResolved];
}
