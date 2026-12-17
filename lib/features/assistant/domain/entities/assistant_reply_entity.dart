import 'package:equatable/equatable.dart';
import 'assistant_court_card.dart';
import 'pending_booking_entity.dart';

/// Kết quả 1 lượt hỏi Trợ lý ảo — tách riêng [ChatMessageEntity] vì đây là
/// dữ liệu thô từ Worker (chưa gắn vào danh sách hội thoại hiển thị).
class AssistantReplyEntity extends Equatable {
  final String reply;
  final PendingBookingEntity? pendingBooking;
  final List<AssistantCourtCard> courts;

  /// Tên các function model đã gọi trong lượt này (phục vụ đánh giá thực nghiệm).
  final List<String> functionsCalled;

  const AssistantReplyEntity({
    required this.reply,
    this.pendingBooking,
    this.courts = const [],
    this.functionsCalled = const [],
  });

  @override
  List<Object?> get props => [reply, pendingBooking, courts, functionsCalled];
}
