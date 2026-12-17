import '../../domain/entities/assistant_court_card.dart';
import '../../domain/entities/assistant_reply_entity.dart';
import 'pending_booking_model.dart';

class AssistantReplyModel extends AssistantReplyEntity {
  const AssistantReplyModel({
    required super.reply,
    super.pendingBooking,
    super.courts,
    super.functionsCalled,
  });

  factory AssistantReplyModel.fromJson(Map<String, dynamic> json) {
    final pendingBookingJson = json['pendingBooking'] as Map<String, dynamic>?;
    return AssistantReplyModel(
      reply: json['reply'] as String,
      pendingBooking: pendingBookingJson == null ? null : PendingBookingModel.fromJson(pendingBookingJson),
      courts: [
        for (final c in (json['courts'] as List? ?? const []))
          AssistantCourtCard.fromJson(Map<String, dynamic>.from(c as Map)),
      ],
      functionsCalled: (json['functionsCalled'] as List? ?? const []).cast<String>(),
    );
  }
}
