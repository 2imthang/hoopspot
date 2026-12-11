import '../../domain/entities/pending_booking_entity.dart';

class PendingBookingModel extends PendingBookingEntity {
  const PendingBookingModel({
    required super.courtId,
    required super.courtName,
    required super.pricePerSlot,
    required super.date,
    required super.timeSlot,
  });

  factory PendingBookingModel.fromJson(Map<String, dynamic> json) {
    return PendingBookingModel(
      courtId: json['courtId'] as String,
      courtName: json['courtName'] as String,
      pricePerSlot: json['pricePerSlot'] as int,
      date: json['date'] as String,
      timeSlot: json['timeSlot'] as String,
    );
  }
}
