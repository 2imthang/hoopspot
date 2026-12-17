import 'package:equatable/equatable.dart';
import 'day_schedule.dart';

/// Keys for [CourtEntity.weeklySchedule] — matches `DateTime.weekday` order
/// (mon..sun) so converting between the two is straightforward.
enum Weekday { mon, tue, wed, thu, fri, sat, sun }

class CourtEntity extends Equatable {
  final String id;
  final String ownerId;

  /// Tên chủ sân, lưu kèm trong document sân (người chơi không có quyền đọc
  /// `users` của người khác). Sân cũ chưa có field này -> chuỗi rỗng.
  final String ownerName;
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

  /// Ngày nghỉ đặc biệt (`yyyy-MM-dd`) — sân đóng cả ngày dù lịch tuần đang
  /// mở (lễ, sửa sân…). Chủ sân thêm/bớt ở màn "Giờ hoạt động".
  final List<String> closedDates;
  final DateTime createdAt;

  /// Điểm đánh giá trung bình + số lượt (gom từ `reviews`, bỏ đánh giá bị
  /// ẩn) — không lưu trong document sân, tính lúc tải danh sách.
  final double ratingAverage;
  final int ratingCount;

  const CourtEntity({
    required this.id,
    required this.ownerId,
    this.ownerName = '',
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
    this.closedDates = const [],
    required this.createdAt,
    this.ratingAverage = 0,
    this.ratingCount = 0,
  });

  bool isClosedOn(String dateKey) => closedDates.contains(dateKey);

  CourtEntity copyWith({bool? isOutdoor, bool? isHidden}) {
    return CourtEntity(
      id: id,
      ownerId: ownerId,
      ownerName: ownerName,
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
      closedDates: closedDates,
      createdAt: createdAt,
      ratingAverage: ratingAverage,
      ratingCount: ratingCount,
    );
  }

  @override
  List<Object?> get props => [
    id,
    ownerId,
    ownerName,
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
    closedDates,
    createdAt,
    ratingAverage,
    ratingCount,
  ];
}
