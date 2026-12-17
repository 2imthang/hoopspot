import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecase/usecase.dart';
import '../../../booking/domain/entities/booking_entity.dart';
import '../../../court/domain/entities/court_entity.dart';
import '../../../court/domain/usecases/get_court_by_id_usecase.dart';
import '../../domain/derive_transaction_status.dart';
import '../../domain/usecases/get_all_transactions_usecase.dart';

part 'transactions_state.dart';

/// TASK-035 — "Giao dịch" (chỉ Admin), khớp mockup `docs/screens/
/// transactions list.png`. Người dùng đã chọn dựng màn này từ `bookings`
/// (không phải collection `payments` thật) — mỗi booking đã rời
/// `pendingPayment` là 1 "giao dịch", vì `payments` chỉ lưu theo lượt
/// thanh toán (có thể gộp nhiều booking, không có tên khách/sân, không
/// track trạng thái hoàn tiền), còn mockup + nhu cầu "tìm theo mã
/// booking/user để hỗ trợ khiếu nại" thực chất là thao tác trên booking.
class TransactionsCubit extends Cubit<TransactionsState> {
  final GetAllTransactionsUseCase getAllTransactionsUseCase;
  final GetCourtByIdUseCase getCourtByIdUseCase;

  final Map<String, CourtEntity> _courts = {};
  List<BookingEntity> _allBookings = const [];
  TransactionFilter _filter = TransactionFilter.all;
  String _query = '';

  TransactionsCubit({
    required this.getAllTransactionsUseCase,
    required this.getCourtByIdUseCase,
  }) : super(const TransactionsLoading());

  Future<void> load() async {
    emit(const TransactionsLoading());
    final result = await getAllTransactionsUseCase(const NoParams());
    await result.fold(
      (failure) async => emit(TransactionsError(failure.message)),
      (bookings) async {
        _allBookings = bookings;

        final missingCourtIds = bookings
            .map((b) => b.courtId)
            .toSet()
            .difference(_courts.keys.toSet());
        for (final courtId in missingCourtIds) {
          final courtResult = await getCourtByIdUseCase(
            GetCourtByIdParams(courtId),
          );
          courtResult.fold((_) {}, (court) => _courts[courtId] = court);
        }

        _emit();
      },
    );
  }

  void setFilter(TransactionFilter filter) {
    _filter = filter;
    _emit();
  }

  void setQuery(String query) {
    _query = query;
    _emit();
  }

  void _emit() {
    final query = _query.trim().toLowerCase();
    final items = _allBookings
        .map(
          (booking) => TransactionItem(
            booking: booking,
            courtName: _courts[booking.courtId]?.name ?? 'Sân bóng rổ',
            status: deriveTransactionStatus(booking),
          ),
        )
        .where(_matchesFilter)
        .where(
          (item) =>
              query.isEmpty ||
              item.booking.id.toLowerCase().contains(query) ||
              item.booking.userName.toLowerCase().contains(query),
        )
        .toList();
    emit(
      TransactionsLoaded(
        items: items,
        filter: _filter,
        query: _query,
        totals: _totals(),
      ),
    );
  }

  TransactionTotals _totals() {
    var collected = 0;
    var refunded = 0;
    for (final booking in _allBookings) {
      // "Thất bại" = VNPay báo thanh toán lỗi, chưa từng thu tiền → bỏ qua.
      // Đã hoàn tiền vẫn tính vào "Đã thu" (tiền đã vào rồi mới hoàn ra),
      // đồng thời cộng vào "Đã hoàn".
      final status = deriveTransactionStatus(booking);
      if (status == TransactionStatus.failed) continue;
      collected += booking.pricePerSlot;
      if (status == TransactionStatus.refunded) refunded += booking.pricePerSlot;
    }
    return TransactionTotals(
      collected: collected,
      refunded: refunded,
      count: _allBookings.length,
    );
  }

  bool _matchesFilter(TransactionItem item) {
    switch (_filter) {
      case TransactionFilter.all:
        return true;
      case TransactionFilter.success:
        return item.status == TransactionStatus.success;
      case TransactionFilter.refunded:
        return item.status == TransactionStatus.refunded;
      case TransactionFilter.refundIssue:
        return item.status == TransactionStatus.refundPending ||
            item.status == TransactionStatus.refundFailed;
      case TransactionFilter.failed:
        return item.status == TransactionStatus.failed;
    }
  }
}
