import '../../domain/entities/assistant_reply_entity.dart';
import 'pending_booking_model.dart';

class AssistantReplyModel extends AssistantReplyEntity {
  const AssistantReplyModel({required super.reply, super.pendingBooking});

  factory AssistantReplyModel.fromJson(Map<String, dynamic> json) {
    final pendingBookingJson = json['pendingBooking'] as Map<String, dynamic>?;
    return AssistantReplyModel(
      reply: json['reply'] as String,
      pendingBooking: pendingBookingJson == null
          ? null
          : PendingBookingModel.fromJson(pendingBookingJson),
    );
  }
}
