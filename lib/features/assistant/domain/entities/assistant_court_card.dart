import 'package:equatable/equatable.dart';

/// Thẻ sân Trợ lý ảo gửi kèm câu trả lời (kết quả tìm kiếm / so sánh) —
/// app vẽ thành card chạm được để mở trang chi tiết sân.
class AssistantCourtCard extends Equatable {
  final String courtId;
  final String name;
  final String address;
  final int pricePerSlot;
  final bool isOutdoor;
  final String? imageUrl;
  final double ratingAverage;
  final int ratingCount;
  final double? distanceKm;

  const AssistantCourtCard({
    required this.courtId,
    required this.name,
    required this.address,
    required this.pricePerSlot,
    required this.isOutdoor,
    this.imageUrl,
    this.ratingAverage = 0,
    this.ratingCount = 0,
    this.distanceKm,
  });

  factory AssistantCourtCard.fromJson(Map<String, dynamic> json) => AssistantCourtCard(
    courtId: json['courtId'] as String,
    name: json['name'] as String? ?? '',
    address: json['address'] as String? ?? '',
    pricePerSlot: (json['pricePerSlot'] as num?)?.toInt() ?? 0,
    isOutdoor: json['isOutdoor'] as bool? ?? false,
    imageUrl: json['imageUrl'] as String?,
    ratingAverage: (json['ratingAverage'] as num?)?.toDouble() ?? 0,
    ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
    distanceKm: (json['distanceKm'] as num?)?.toDouble(),
  );

  @override
  List<Object?> get props => [courtId, name, address, pricePerSlot, isOutdoor, imageUrl, ratingAverage, ratingCount, distanceKm];
}
