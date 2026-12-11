import 'package:equatable/equatable.dart';
import 'pending_booking_entity.dart';

/// Kết quả 1 lượt hỏi Trợ lý ảo — tách riêng [ChatMessageEntity] vì đây là
/// dữ liệu thô từ Worker (chưa gắn vào danh sách hội thoại hiển thị).
class AssistantReplyEntity extends Equatable {
  final String reply;
  final PendingBookingEntity? pendingBooking;

  const AssistantReplyEntity({required this.reply, this.pendingBooking});

  @override
  List<Object?> get props => [reply, pendingBooking];
}
