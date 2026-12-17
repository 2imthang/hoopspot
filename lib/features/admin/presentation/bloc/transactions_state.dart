part of 'transactions_cubit.dart';

enum TransactionFilter { all, success, refunded, refundIssue, failed }

/// Trạng thái giao dịch suy ra từ `BookingEntity.status`/`refundStatus` —
/// xem doc comment [TransactionsCubit._deriveStatus].
/// - success: đã thu tiền (kể cả hủy sát giờ không được hoàn).
/// - refunded: đã hoàn tiền thành công qua VNPay.
/// - refundPending: chờ Quản trị viên xử lý hoàn tiền (VD xung đột ca).
/// - refundFailed: VNPay từ chối hoàn tiền.
/// - failed: thanh toán không thành công, chưa thu tiền.
enum TransactionStatus { success, refunded, refundPending, refundFailed, failed }

class TransactionItem extends Equatable {
  final BookingEntity booking;
  final String courtName;
  final TransactionStatus status;

  const TransactionItem({
    required this.booking,
    required this.courtName,
    required this.status,
  });

  @override
  List<Object?> get props => [booking, courtName, status];
}

abstract class TransactionsState extends Equatable {
  const TransactionsState();

  @override
  List<Object?> get props => [];
}

class TransactionsLoading extends TransactionsState {
  const TransactionsLoading();
}

class TransactionsError extends TransactionsState {
  final String message;

  const TransactionsError(this.message);

  @override
  List<Object?> get props => [message];
}

/// Tổng trên TOÀN BỘ giao dịch (không theo bộ lọc) cho dòng tóm tắt.
class TransactionTotals extends Equatable {
  final int collected;
  final int refunded;
  final int count;

  const TransactionTotals({
    required this.collected,
    required this.refunded,
    required this.count,
  });

  static const empty = TransactionTotals(collected: 0, refunded: 0, count: 0);

  @override
  List<Object?> get props => [collected, refunded, count];
}

class TransactionsLoaded extends TransactionsState {
  final List<TransactionItem> items;
  final TransactionFilter filter;
  final String query;
  final TransactionTotals totals;

  const TransactionsLoaded({
    required this.items,
    required this.filter,
    required this.query,
    this.totals = TransactionTotals.empty,
  });

  TransactionsLoaded copyWith({
    List<TransactionItem>? items,
    TransactionFilter? filter,
    String? query,
  }) {
    return TransactionsLoaded(
      items: items ?? this.items,
      filter: filter ?? this.filter,
      query: query ?? this.query,
      totals: totals,
    );
  }

  @override
  List<Object?> get props => [items, filter, query, totals];
}
