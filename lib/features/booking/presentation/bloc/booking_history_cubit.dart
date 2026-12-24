import 'dart:async';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../court/domain/usecases/get_court_by_id_usecase.dart';
import '../../../review/domain/usecases/get_my_reviewed_booking_ids_usecase.dart';
import '../../domain/entities/booking_display_status.dart';
import '../../domain/entities/booking_entity.dart';
import '../../domain/usecases/cancel_booking_usecase.dart';
import '../../domain/usecases/watch_my_bookings_usecase.dart';

part 'booking_history_state.dart';

enum BookingHistoryFilter { all, upcoming, played, cancelled }

/// TASK-027 — danh sách booking của user + hủy lịch (gọi thật Worker
/// `/refund` xây ở TASK-025). Không tự cập nhật `status`/`refundStatus` sau
/// khi hủy — Worker ghi Firestore thật, [WatchMyBookingsUseCase]'s stream tự
/// đẩy trạng thái mới về UI, không cần refetch thủ công.
class BookingHistoryCubit extends Cubit<BookingHistoryState> {
  final String userId;
  final WatchMyBookingsUseCase watchMyBookingsUseCase;
  final GetCourtByIdUseCase getCourtByIdUseCase;
  final CancelBookingUseCase cancelBookingUseCase;
  final GetMyReviewedBookingIdsUseCase getMyReviewedBookingIdsUseCase;

  StreamSubscription<List<BookingEntity>>? _subscription;
  final Map<String, String> _courtNames = {};
  Set<String> _reviewedBookingIds = {};
  List<BookingEntity> _allBookings = const [];
  BookingHistoryFilter _filter = BookingHistoryFilter.all;

  BookingHistoryCubit({
    required this.userId,
    required this.watchMyBookingsUseCase,
    required this.getCourtByIdUseCase,
    required this.cancelBookingUseCase,
    required this.getMyReviewedBookingIdsUseCase,
  }) : super(const BookingHistoryLoading()) {
    _subscribe();
  }

  void _subscribe() {
    _subscription?.cancel();
    _subscription = watchMyBookingsUseCase(userId).listen(
      _onBookingsUpdate,
      onError: (_) =>
          emit(const BookingHistoryError('Không thể tải lịch sử đặt sân')),
    );
  }

  /// Đăng ký lại stream từ đầu — dùng cho nút "Thử lại" ở [BookingHistoryError].
  void retry() {
    emit(const BookingHistoryLoading());
    _subscribe();
  }

  Future<void> _onBookingsUpdate(List<BookingEntity> bookings) async {
    _allBookings = bookings;

    final missingCourtIds = bookings
        .map((b) => b.courtId)
        .toSet()
        .difference(_courtNames.keys.toSet());
    for (final courtId in missingCourtIds) {
      final result = await getCourtByIdUseCase(GetCourtByIdParams(courtId));
      result.fold((_) {}, (court) => _courtNames[courtId] = court.name);
    }

    await _loadReviewedBookingIds();
    _emit();
  }

  Future<void> _loadReviewedBookingIds() async {
    final result = await getMyReviewedBookingIdsUseCase(userId);
    result.fold((_) {}, (ids) => _reviewedBookingIds = ids);
  }

  /// Gọi sau khi [WriteReviewPage] gửi đánh giá thành công — ghi review
  /// không đổi `bookings` doc nên stream không tự đẩy cập nhật, phải refetch
  /// thủ công để ẩn nút "Viết đánh giá" ngay.
  Future<void> refreshReviewedIds() async {
    await _loadReviewedBookingIds();
    _emit();
  }

  void setFilter(BookingHistoryFilter filter) {
    _filter = filter;
    _emit();
  }

  Future<void> cancelBooking(String bookingId) async {
    final current = state;
    if (current is! BookingHistoryLoaded) return;

    emit(current.copyWith(cancellingBookingId: bookingId, clearMessage: true));
    final result = await cancelBookingUseCase(
      CancelBookingParams(userId: userId, bookingId: bookingId),
    );
    result.fold(
      (failure) => emit(
        state is BookingHistoryLoaded
            ? (state as BookingHistoryLoaded).copyWith(
                cancellingBookingId: null,
                message: failure.message,
              )
            : current,
      ),
      // Thành công thì không cần tự đổi state — booking stream (Firestore)
      // sẽ tự đẩy `status`/`refundStatus` mới khi Worker ghi xong.
      (_) {
        if (state is BookingHistoryLoaded) {
          emit(
            (state as BookingHistoryLoaded).copyWith(
              cancellingBookingId: null,
              message: 'Đã hủy lượt đặt sân',
            ),
          );
        }
      },
    );
  }

  void _emit() {
    final previous = state is BookingHistoryLoaded
        ? state as BookingHistoryLoaded
        : null;
    final items = _allBookings
        .where(_matchesFilter)
        .map(
          (booking) => BookingHistoryItem(
            booking: booking,
            courtName: _courtNames[booking.courtId] ?? 'Sân bóng rổ',
            hasSlotEnded: booking.hasSlotEnded(),
            hasReviewed: _reviewedBookingIds.contains(booking.id),
          ),
        )
        .toList();
    emit(
      BookingHistoryLoaded(
        items: items,
        filter: _filter,
        cancellingBookingId: previous?.cancellingBookingId,
      ),
    );
  }

  /// Đơn quá 10 phút chưa thanh toán ([BookingDisplayStatus.expired]) bị
  /// ẩn ở mọi bộ lọc — slot đã nhả, với người dùng coi như chưa từng đặt,
  /// giữ lại chỉ làm rối danh sách.
  bool _matchesFilter(BookingEntity booking) {
    final status = booking.displayStatus();
    if (status == BookingDisplayStatus.expired) return false;
    switch (_filter) {
      case BookingHistoryFilter.all:
        return true;
      case BookingHistoryFilter.upcoming:
        return status == BookingDisplayStatus.awaitingPayment ||
            status == BookingDisplayStatus.confirmed;
      case BookingHistoryFilter.played:
        return status == BookingDisplayStatus.completed;
      case BookingHistoryFilter.cancelled:
        return status == BookingDisplayStatus.cancelled ||
            status == BookingDisplayStatus.refunded ||
            status == BookingDisplayStatus.refundProcessing;
    }
  }

  @override
  Future<void> close() {
    _subscription?.cancel();
    return super.close();
  }
}
