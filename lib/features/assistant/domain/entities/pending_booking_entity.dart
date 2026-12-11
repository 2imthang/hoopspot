import 'package:equatable/equatable.dart';

/// 1 đề xuất đặt sân do Trợ lý ảo đưa ra — CHỈ là gợi ý để người dùng tự
/// xác nhận, không phải booking đã tạo thật. `courtName`/`pricePerSlot` ở
/// đây chỉ dùng để hiển thị ngay trong bong bóng chat; khi người dùng bấm
/// xác nhận, [ChatCubit] luôn tự tải lại [CourtEntity] đầy đủ qua
/// `GetCourtByIdUseCase` trước khi tạo booking thật — không tin số liệu do
/// model AI trả về cho bất kỳ thao tác ghi dữ liệu nào.
class PendingBookingEntity extends Equatable {
  final String courtId;
  final String courtName;
  final int pricePerSlot;

  /// `yyyy-MM-dd`.
  final String date;

  /// Ví dụ `06:00-08:00`.
  final String timeSlot;

  const PendingBookingEntity({
    required this.courtId,
    required this.courtName,
    required this.pricePerSlot,
    required this.date,
    required this.timeSlot,
  });

  @override
  List<Object?> get props => [courtId, courtName, pricePerSlot, date, timeSlot];
}
