import 'package:dartz/dartz.dart';
import '../../../../core/error/failures.dart';
import '../entities/booking_entity.dart';
import '../entities/slot_lock_status.dart';

abstract class BookingRepository {
  /// Creates a booking for the given (courtId, date, timeSlot), holding it
  /// as `pendingPayment` for 10 minutes. Uses a Firestore transaction so
  /// two users booking the same slot at the same time can't both succeed —
  /// returns [SlotUnavailableFailure] for whichever one loses the race.
  Future<Either<Failure, BookingEntity>> createBooking({
    required String courtId,
    required String ownerId,
    required String date,
    required String timeSlot,
    required int pricePerSlot,
  });

  /// Các ca của [courtId] + [date] đang bị chiếm, kèm lý do (đang giữ chỗ /
  /// đã đặt / chủ sân khoá) — ca hết hạn giữ chỗ hoặc đã hủy coi như trống.
  Future<Either<Failure, Map<String, SlotLockStatus>>> getBookedSlots({
    required String courtId,
    required String date,
  });

  /// Chủ sân khoá / mở lại 1 ca ([blocked]).
  Future<Either<Failure, Unit>> setSlotBlocked({
    required String courtId,
    required String date,
    required String timeSlot,
    required bool blocked,
  });

  /// Real-time updates for [bookingIds] — used by the Payment screen
  /// (TASK-023) to detect the moment IPN (TASK-021) flips a booking to
  /// `confirmed`/`cancelled`, instead of a manually-timed polling loop.
  Stream<List<BookingEntity>> watchBookingsStatus(List<String> bookingIds);

  /// Toàn bộ booking của 1 user — Booking History (TASK-027).
  Stream<List<BookingEntity>> watchMyBookings(String userId);

  /// Hủy 1 booking đã `confirmed` qua Worker (áp rule ≥6 tiếng + gọi VNPay
  /// Refund thật — TASK-025). Không tự sửa Firestore ở đây: Worker ghi
  /// `status`/`refundStatus` thật, [watchMyBookings]/[watchBookingsStatus]
  /// sẽ tự cập nhật UI qua stream khi Worker ghi xong.
  Future<Either<Failure, void>> cancelBooking({
    required String userId,
    required String bookingId,
  });

  /// Toàn bộ booking tại 1 sân của chính Owner đang đăng nhập (TASK-031,
  /// dùng để chặn xóa sân đang có booking `confirmed` trong tương lai —
  /// functional-spec 4.10).
  Future<Either<Failure, List<BookingEntity>>> getOwnerCourtBookings(
    String courtId,
  );

  /// Toàn bộ booking tại MỌI sân của Owner — "Đặt sân của khách" (TASK-032).
  Stream<List<BookingEntity>> watchOwnerBookings(String ownerId);

  /// Owner đánh dấu hủy do mưa cho 1 booking `confirmed` tại sân
  /// `isOutdoor` của chính mình — hoàn 100% ngay qua Worker (TASK-026),
  /// không áp rule ≥6 tiếng. Cũng không tự sửa Firestore ở đây, giống
  /// [cancelBooking].
  Future<Either<Failure, void>> rainCancelBooking({
    required String ownerId,
    required String bookingId,
  });

  /// Admin (TASK-035) — mọi booking đã rời `pendingPayment`, tức đã có kết
  /// quả giao dịch (thành công/hoàn tiền/thất bại), mới nhất trước.
  Future<Either<Failure, List<BookingEntity>>> getAllTransactions();
}
