import 'package:equatable/equatable.dart';

/// 1 đề xuất đặt sân do Trợ lý ảo đưa ra — CHỈ là gợi ý để người dùng tự
/// xác nhận, không phải lượt đặt đã tạo thật. `courtName`/`pricePerSlot` ở
/// đây chỉ dùng để hiển thị; khi người dùng bấm xác nhận, [ChatCubit] luôn
/// tải lại [CourtEntity] đầy đủ qua `GetCourtByIdUseCase` trước khi tạo
/// lượt đặt — không tin số liệu do model AI trả về cho thao tác ghi dữ liệu.
class PendingBookingEntity extends Equatable {
  final String courtId;
  final String courtName;
  final int pricePerSlot;

  /// `yyyy-MM-dd`.
  final String date;

  /// 1 hoặc nhiều ca của cùng 1 ngày, ví dụ `['18:00-20:00', '20:00-22:00']`.
  final List<String> timeSlots;

  const PendingBookingEntity({
    required this.courtId,
    required this.courtName,
    required this.pricePerSlot,
    required this.date,
    required this.timeSlots,
  });

  int get totalAmount => pricePerSlot * timeSlots.length;

  @override
  List<Object?> get props => [courtId, courtName, pricePerSlot, date, timeSlots];
}
