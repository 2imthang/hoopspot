import 'package:equatable/equatable.dart';
import 'day_schedule.dart';

/// Keys for [CourtEntity.weeklySchedule] — matches `DateTime.weekday` order
/// (mon..sun) so converting between the two is straightforward.
enum Weekday { mon, tue, wed, thu, fri, sat, sun }

class CourtEntity extends Equatable {
  final String id;
  final String ownerId;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final List<String> imageUrls;
  final int pricePerSlot;
  final List<String> amenities;

  /// Số điện thoại liên hệ của sân (Chủ sân tự nhập, có thể để trống) —
  /// người chơi bấm để gọi hỏi trước khi đặt. Sân tạo trước khi có field
  /// này thì Firestore không có key → coi như chuỗi rỗng.
  final String phone;
  final bool isOutdoor;
  final bool isHidden;
  final Map<Weekday, DaySchedule> weeklySchedule;
  final DateTime createdAt;

  const CourtEntity({
    required this.id,
    required this.ownerId,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.imageUrls,
    required this.pricePerSlot,
    required this.amenities,
    this.phone = '',
    required this.isOutdoor,
    required this.isHidden,
    required this.weeklySchedule,
    required this.createdAt,
  });

  CourtEntity copyWith({bool? isOutdoor, bool? isHidden}) {
    return CourtEntity(
      id: id,
      ownerId: ownerId,
      name: name,
      address: address,
      latitude: latitude,
      longitude: longitude,
      imageUrls: imageUrls,
      pricePerSlot: pricePerSlot,
      amenities: amenities,
      phone: phone,
      isOutdoor: isOutdoor ?? this.isOutdoor,
      isHidden: isHidden ?? this.isHidden,
      weeklySchedule: weeklySchedule,
      createdAt: createdAt,
    );
  }

  @override
  List<Object?> get props => [
    id,
    ownerId,
    name,
    address,
    latitude,
    longitude,
    imageUrls,
    pricePerSlot,
    amenities,
    phone,
    isOutdoor,
    isHidden,
    weeklySchedule,
    createdAt,
  ];
}
