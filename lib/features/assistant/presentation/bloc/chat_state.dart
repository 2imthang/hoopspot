part of 'chat_cubit.dart';

/// 1 lần đặt sân vừa được tạo thật từ Trợ lý ảo — [ChatPage] lắng nghe field
/// này để chuyển sang [TermsConfirmationPage] (đúng luồng thanh toán có sẵn,
/// không làm luồng riêng). `nonce` chỉ để đảm bảo 2 lần đặt liên tiếp với
/// dữ liệu giống nhau vẫn là 2 giá trị Equatable khác nhau, listener không
/// bị bỏ lỡ lần thứ 2.
class BookingConfirmedEvent extends Equatable {
  final CourtEntity court;
  final DateTime date;
  final List<String> timeSlots;
  final List<String> bookingIds;
  final String userId;
  final int nonce;

  const BookingConfirmedEvent({
    required this.court,
    required this.date,
    required this.timeSlots,
    required this.bookingIds,
    required this.userId,
    required this.nonce,
  });

  @override
  List<Object?> get props => [court, date, timeSlots, bookingIds, userId, nonce];
}

class ChatState extends Equatable {
  final List<ChatMessageEntity> messages;
  final bool sending;

  /// Index trong [messages] đang chờ xác nhận đặt sân (hiện loading trên
  /// đúng thẻ đó) — null nếu không có thẻ nào đang xử lý.
  final int? confirmingIndex;

  final BookingConfirmedEvent? bookingEvent;

  const ChatState({
    required this.messages,
    this.sending = false,
    this.confirmingIndex,
    this.bookingEvent,
  });

  ChatState copyWith({
    List<ChatMessageEntity>? messages,
    bool? sending,
    int? confirmingIndex,
    bool clearConfirmingIndex = false,
    BookingConfirmedEvent? bookingEvent,
  }) {
    return ChatState(
      messages: messages ?? this.messages,
      sending: sending ?? this.sending,
      confirmingIndex:
          clearConfirmingIndex ? null : (confirmingIndex ?? this.confirmingIndex),
      bookingEvent: bookingEvent ?? this.bookingEvent,
    );
  }

  @override
  List<Object?> get props => [messages, sending, confirmingIndex, bookingEvent];
}
