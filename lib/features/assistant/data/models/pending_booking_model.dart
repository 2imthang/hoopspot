import '../../domain/entities/pending_booking_entity.dart';

class PendingBookingModel extends PendingBookingEntity {
  const PendingBookingModel({
    required super.courtId,
    required super.courtName,
    required super.pricePerSlot,
    required super.date,
    required super.timeSlots,
  });

  factory PendingBookingModel.fromJson(Map<String, dynamic> json) {
    final slots = json['timeSlots'] as List?;
    return PendingBookingModel(
      courtId: json['courtId'] as String,
      courtName: json['courtName'] as String,
      pricePerSlot: (json['pricePerSlot'] as num).toInt(),
      date: json['date'] as String,
      // Worker cũ chỉ trả 1 ca trong `timeSlot`.
      timeSlots: slots != null ? slots.cast<String>() : [json['timeSlot'] as String],
    );
  }
}
