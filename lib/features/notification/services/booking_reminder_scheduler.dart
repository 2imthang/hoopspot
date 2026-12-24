import 'dart:async';
import '../../../core/services/notification_service.dart';
import '../../../core/utils/vn_time.dart';
import '../../booking/domain/entities/booking_entity.dart';
import '../../booking/domain/usecases/watch_my_bookings_usecase.dart';
import '../../court/domain/usecases/get_court_by_id_usecase.dart';

/// TASK-030 — dịch vụ nền (không phải Cubit, không có UI state riêng) chạy
/// suốt phiên đăng nhập: nghe live mọi booking của user, tự lên lịch nhắc
/// khi 1 booking chuyển `confirmed`, tự hủy lịch nhắc khi không còn
/// `confirmed` nữa (user tự hủy, hết hạn hoàn tiền, Owner hủy do mưa...) —
/// tất cả các luồng đó cuối cùng đều chỉ đổi `status` trên cùng 1 Firestore
/// doc, nên nghe đúng 1 stream này là đủ, không cần móc riêng vào từng nơi.
///
/// Được `start()` 1 lần ở `routeAfterAuth` (giống [FavoriteCubit] — bài học
/// từ TASK-028: phải là dịch vụ sống suốt phiên app, không gắn vào 1 trang
/// cụ thể, vì user có thể không bao giờ mở tab "Lịch sử").
class BookingReminderScheduler {
  final WatchMyBookingsUseCase watchMyBookingsUseCase;
  final GetCourtByIdUseCase getCourtByIdUseCase;
  final NotificationService notificationService;

  StreamSubscription<List<BookingEntity>>? _subscription;
  final Map<String, String> _courtNames = {};

  BookingReminderScheduler({
    required this.watchMyBookingsUseCase,
    required this.getCourtByIdUseCase,
    required this.notificationService,
  });

  void start(String userId) {
    stop();
    // Dịch vụ nền, không có UI để hiện lỗi — chỉ cần không văng exception
    // chưa bắt ra ngoài Zone nếu stream lỗi (vd mất quyền tạm thời khi đổi
    // role). Booking mới vẫn được nhắc lại bình thường ở lần `start()` kế
    // tiếp (đăng nhập lại).
    _subscription = watchMyBookingsUseCase(userId).listen(_reconcile, onError: (_) {});
  }

  void stop() {
    _subscription?.cancel();
    _subscription = null;
  }

  /// Đăng xuất: dừng nghe và gỡ mọi nhắc lịch đang chờ trên máy.
  Future<void> clear() async {
    stop();
    await notificationService.cancelAllReminders();
  }

  Future<void> _reconcile(List<BookingEntity> bookings) async {
    final pendingIds = await notificationService.pendingNotificationIds();
    final keepIds = <int>{};

    for (final booking in bookings) {
      final hasScheduled = notificationService.hasScheduledReminder(
        booking.id,
        pendingIds,
      );
      final playStart = parseSlotStartUtc(booking.date, booking.timeSlot);
      final alreadyPlayed = !playStart.isAfter(DateTime.now().toUtc());

      // Chỉ booking `confirmed` và CHƯA tới giờ chơi mới cần nhắc. Mọi
      // trường hợp khác (chưa thanh toán, đã hủy... hoặc đã tới/qua giờ chơi
      // từ lâu) đều phải dọn nhắc lịch nếu trước đó từng lên lịch — thiếu vế
      // "đã qua giờ chơi" từng khiến nhắc lịch của booking cũ (vài tháng
      // trước) treo "đang chờ" mãi mãi trong tab Thông báo, vì trạng thái
      // `confirmed` không bao giờ tự đổi chỉ vì thời gian trôi qua.
      if (booking.status == BookingStatus.confirmed && !alreadyPlayed) {
        keepIds.addAll(notificationService.reminderIdsFor(booking.id));
        if (hasScheduled) continue;
        final courtName = await _resolveCourtName(booking.courtId);
        await notificationService.scheduleBookingReminders(
          bookingId: booking.id,
          courtName: courtName,
          playStartUtc: playStart,
        );
      } else if (hasScheduled) {
        await notificationService.cancelBookingReminders(booking.id);
      }
    }

    // Nhắc lịch "mồ côi": booking không còn trong danh sách (đã bị xóa) hoặc
    // của tài khoản đăng nhập trước đó trên cùng máy — vòng lặp trên không
    // bao giờ gặp lại chúng nên phải dọn riêng. App chỉ lên lịch thông báo
    // nhắc lịch, nên mọi ID ngoài `keepIds` đều là thừa.
    for (final id in pendingIds.difference(keepIds)) {
      await notificationService.cancelById(id);
    }
  }

  Future<String> _resolveCourtName(String courtId) async {
    final cached = _courtNames[courtId];
    if (cached != null) return cached;
    final result = await getCourtByIdUseCase(GetCourtByIdParams(courtId));
    return result.fold((_) => 'bóng rổ', (court) {
      _courtNames[courtId] = court.name;
      return court.name;
    });
  }

}
