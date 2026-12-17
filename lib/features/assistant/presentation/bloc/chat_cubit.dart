import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/error/failures.dart';
import '../../../booking/domain/usecases/create_booking_usecase.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../../court/domain/usecases/get_court_by_id_usecase.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/entities/pending_booking_entity.dart';
import '../../domain/usecases/send_chat_message_usecase.dart';

part 'chat_state.dart';

/// `yyyy-MM-dd` -> [DateTime] đúng giờ 00:00 local — chỉ dùng field ngày,
/// không cần giờ, nên không cần parse timezone phức tạp.
DateTime _parseDateKey(String key) {
  final parts = key.split('-').map(int.parse).toList();
  return DateTime(parts[0], parts[1], parts[2]);
}

/// Hội thoại với Trợ lý ảo (Google Gemini API qua Cloudflare Worker — xem
/// `assistant-chat.ts`). Model chỉ được ĐỀ XUẤT khung giờ qua
/// [PendingBookingEntity]; việc tạo booking thật luôn đi qua đúng
/// [CreateBookingUseCase] đã dùng ở luồng đặt sân thủ công (cùng transaction
/// chống trùng slot, cùng Security Rules) — không có đường tắt nào khác để
/// ghi `bookings`/`slotLocks`, dù người dùng gõ tay hay nói chuyện với AI.
class ChatCubit extends Cubit<ChatState> {
  final SendChatMessageUseCase sendChatMessageUseCase;
  final GetCourtByIdUseCase getCourtByIdUseCase;
  final CreateBookingUseCase createBookingUseCase;
  final String userId;

  int _bookingEventNonce = 0;

  ChatCubit({
    required this.sendChatMessageUseCase,
    required this.getCourtByIdUseCase,
    required this.createBookingUseCase,
    required this.userId,
  }) : super(
         const ChatState(
           messages: [
             ChatMessageEntity(
               role: ChatRole.assistant,
               text:
                   'Chào bạn! Mình là trợ lý ảo của HoopSpot. Bạn muốn tìm sân bóng rổ ở khu vực nào, tầm giá bao nhiêu?',
             ),
           ],
         ),
       );

  /// Câu hỏi gần nhất bị lỗi — nút "Thử lại" gửi lại đúng câu này.
  String? _lastFailedText;

  Future<void> retryLast() async {
    final text = _lastFailedText;
    if (text == null || state.sending) return;
    // Bỏ cặp (câu hỏi + tin lỗi) cũ để không lặp trong lịch sử gửi lên.
    final trimmed = [...state.messages];
    if (trimmed.isNotEmpty && trimmed.last.isError) trimmed.removeLast();
    if (trimmed.isNotEmpty && trimmed.last.role == ChatRole.user) trimmed.removeLast();
    emit(state.copyWith(messages: trimmed));
    await sendMessage(text);
  }

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty || state.sending) return;

    // Không gửi tin lỗi lên Worker làm ngữ cảnh.
    final historyBeforeThisMessage = state.messages.where((m) => !m.isError).toList();
    final userMessage = ChatMessageEntity(role: ChatRole.user, text: text.trim());
    emit(state.copyWith(messages: [...state.messages, userMessage], sending: true));

    final result = await sendChatMessageUseCase(
      SendChatMessageParams(history: historyBeforeThisMessage, message: text.trim()),
    );

    result.fold(
      (failure) {
        _lastFailedText = text.trim();
        emit(
          state.copyWith(
            messages: [
              ...state.messages,
              ChatMessageEntity(role: ChatRole.assistant, text: failure.message, isError: true),
            ],
            sending: false,
          ),
        );
      },
      (reply) {
        _lastFailedText = null;
        emit(
          state.copyWith(
            messages: [
              ...state.messages,
              ChatMessageEntity(
                role: ChatRole.assistant,
                text: reply.reply,
                pendingBooking: reply.pendingBooking,
                courts: reply.courts,
              ),
            ],
            sending: false,
          ),
        );
      },
    );
  }

  Future<void> confirmBooking(int messageIndex) async {
    final message = state.messages[messageIndex];
    final pending = message.pendingBooking;
    if (pending == null || message.pendingBookingResolved || state.confirmingIndex != null) {
      return;
    }

    emit(state.copyWith(confirmingIndex: messageIndex));

    // Không tin tên sân/giá do model AI trả về cho bước ghi dữ liệu thật —
    // luôn tải lại CourtEntity đầy đủ (giống hệt luồng đặt sân thủ công)
    // để lấy đúng `ownerId`/`pricePerSlot` hiện tại.
    final courtResult = await getCourtByIdUseCase(GetCourtByIdParams(pending.courtId));

    await courtResult.fold(
      (failure) async => _resolvePendingBooking(
        messageIndex,
        'Rất tiếc, không tải được thông tin sân (${failure.message}).',
      ),
      (court) => _createRealBooking(messageIndex, court, pending),
    );
  }

  /// Tạo lượt đặt thật cho từng ca (giống luồng chọn ca thủ công: mỗi ca 1
  /// transaction riêng, cho phép thành công 1 phần nếu có ca vừa bị đặt).
  Future<void> _createRealBooking(
    int messageIndex,
    CourtEntity court,
    PendingBookingEntity pending,
  ) async {
    final createdIds = <String>[];
    final createdSlots = <String>[];
    final failed = <String>[];
    String? otherError;
    for (final slot in pending.timeSlots) {
      final result = await createBookingUseCase(
        CreateBookingParams(
          courtId: court.id,
          ownerId: court.ownerId,
          date: pending.date,
          timeSlot: slot,
          pricePerSlot: court.pricePerSlot,
        ),
      );
      result.fold(
        (failure) {
          failed.add(slot);
          if (failure is! SlotUnavailableFailure) otherError = failure.message;
        },
        (booking) {
          createdIds.add(booking.id);
          createdSlots.add(slot);
        },
      );
    }

    if (createdIds.isEmpty) {
      _resolvePendingBooking(
        messageIndex,
        otherError != null
            ? 'Rất tiếc, $otherError.'
            : 'Rất tiếc, ca ${failed.join(', ')} vừa có người khác giữ chỗ. Bạn muốn chọn ca khác không?',
      );
      return;
    }
    _bookingEventNonce++;
    final note = failed.isEmpty ? '' : ' (ca ${failed.join(', ')} vừa có người đặt nên mình bỏ qua)';
    emit(
      state.copyWith(
        messages: _resolveMessage(
          messageIndex,
          'Đã giữ chỗ ${createdSlots.join(', ')}$note! Mình chuyển bạn sang bước xác nhận & thanh toán nhé.',
        ),
        clearConfirmingIndex: true,
        bookingEvent: BookingConfirmedEvent(
          court: court,
          date: _parseDateKey(pending.date),
          timeSlots: createdSlots,
          bookingIds: createdIds,
          userId: userId,
          nonce: _bookingEventNonce,
        ),
      ),
    );
  }

  void _resolvePendingBooking(int messageIndex, String resultText) {
    emit(
      state.copyWith(
        messages: _resolveMessage(messageIndex, resultText),
        clearConfirmingIndex: true,
      ),
    );
  }

  /// Đánh dấu thẻ đề xuất ở [messageIndex] đã xử lý xong (ẩn nút xác
  /// nhận/huỷ) + thêm 1 tin nhắn trợ lý mới báo kết quả, giữ đúng mạch hội
  /// thoại thay vì chỉ hiện snackbar.
  List<ChatMessageEntity> _resolveMessage(int messageIndex, String resultText) {
    final updated = [...state.messages];
    updated[messageIndex] = updated[messageIndex].copyWith(pendingBookingResolved: true);
    updated.add(ChatMessageEntity(role: ChatRole.assistant, text: resultText));
    return updated;
  }

  void cancelBooking(int messageIndex) {
    final message = state.messages[messageIndex];
    if (message.pendingBooking == null || message.pendingBookingResolved) return;
    emit(
      state.copyWith(
        messages: _resolveMessage(messageIndex, 'Đã huỷ gợi ý này, bạn cứ hỏi tiếp mình nhé.'),
      ),
    );
  }
}
